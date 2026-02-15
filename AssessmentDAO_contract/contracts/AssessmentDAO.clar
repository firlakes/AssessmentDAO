;; title: AssessmentDAO
;; version: 1.0.0
;; summary: Taxpayer coordination protocol for assessment contestation
;; description: Decentralized levy dispute resolution and equity-based appraisal review oracles

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-stake (err u105))
(define-constant err-dispute-closed (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-invalid-amount (err u108))

;; Minimum stake required to submit a dispute (in microSTX)
(define-constant min-dispute-stake u1000000)

;; Dispute status constants
(define-constant status-pending u0)
(define-constant status-under-review u1)
(define-constant status-approved u2)
(define-constant status-rejected u3)
(define-constant status-settled u4)

;; data vars
;;
(define-data-var dispute-nonce uint u0)
(define-data-var oracle-nonce uint u0)
(define-data-var min-oracle-stake uint u5000000)
(define-data-var review-period uint u144) ;; ~24 hours in blocks

;; data maps
;;

;; Property assessment disputes
(define-map disputes
  uint
  {
    taxpayer: principal,
    property-id: (string-ascii 64),
    current-assessment: uint,
    contested-assessment: uint,
    reasoning: (string-utf8 500),
    stake-amount: uint,
    status: uint,
    created-at: uint,
    total-votes-approve: uint,
    total-votes-reject: uint
  }
)

;; Oracle registry - qualified appraisers who can vote
(define-map oracles
  principal
  {
    registered-at: uint,
    stake-amount: uint,
    reputation-score: uint,
    total-reviews: uint,
    active: bool
  }
)

;; Oracle votes on disputes
(define-map dispute-votes
  { dispute-id: uint, oracle: principal }
  {
    vote: bool, ;; true = approve, false = reject
    justification: (string-utf8 300),
    voted-at: uint
  }
)

;; Property assessment history
(define-map assessment-history
  (string-ascii 64)
  {
    last-assessment: uint,
    last-updated: uint,
    dispute-count: uint
  }
)

;; public functions
;;

;; Submit a new assessment dispute
(define-public (submit-dispute
  (property-id (string-ascii 64))
  (current-assessment uint)
  (contested-assessment uint)
  (reasoning (string-utf8 500)))
  (let
    (
      (dispute-id (var-get dispute-nonce))
      (stake-amount min-dispute-stake)
    )
    ;; Validate inputs
    (asserts! (> contested-assessment u0) err-invalid-amount)
    (asserts! (> current-assessment u0) err-invalid-amount)
    (asserts! (not (is-eq current-assessment contested-assessment)) err-invalid-amount)

    ;; Create the dispute
    (map-set disputes dispute-id
      {
        taxpayer: tx-sender,
        property-id: property-id,
        current-assessment: current-assessment,
        contested-assessment: contested-assessment,
        reasoning: reasoning,
        stake-amount: stake-amount,
        status: status-pending,
        created-at: stacks-block-height,
        total-votes-approve: u0,
        total-votes-reject: u0
      }
    )

    ;; Update assessment history
    (map-set assessment-history property-id
      (merge
        (default-to
          { last-assessment: current-assessment, last-updated: stacks-block-height, dispute-count: u0 }
          (map-get? assessment-history property-id)
        )
        { dispute-count: (+ (get dispute-count
          (default-to { last-assessment: u0, last-updated: u0, dispute-count: u0 }
          (map-get? assessment-history property-id))) u1) }
      )
    )

    ;; Increment dispute nonce
    (var-set dispute-nonce (+ dispute-id u1))

    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

    (ok dispute-id)
  )
)

;; Register as an oracle/appraiser
(define-public (register-oracle)
  (let
    (
      (stake-amount (var-get min-oracle-stake))
    )
    ;; Check if already registered
    (asserts! (is-none (map-get? oracles tx-sender)) err-already-exists)

    ;; Register the oracle
    (map-set oracles tx-sender
      {
        registered-at: stacks-block-height,
        stake-amount: stake-amount,
        reputation-score: u100,
        total-reviews: u0,
        active: true
      }
    )

    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

    (ok true)
  )
)

;; Oracle votes on a dispute
(define-public (vote-on-dispute
  (dispute-id uint)
  (vote bool)
  (justification (string-utf8 300)))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (oracle (unwrap! (map-get? oracles tx-sender) err-unauthorized))
    )
    ;; Validate oracle is active
    (asserts! (get active oracle) err-unauthorized)

    ;; Check if dispute is still open for voting
    (asserts! (is-eq (get status dispute) status-pending) err-dispute-closed)

    ;; Check if oracle hasn't voted yet
    (asserts! (is-none (map-get? dispute-votes { dispute-id: dispute-id, oracle: tx-sender }))
      err-already-voted)

    ;; Record the vote
    (map-set dispute-votes { dispute-id: dispute-id, oracle: tx-sender }
      {
        vote: vote,
        justification: justification,
        voted-at: stacks-block-height
      }
    )

    ;; Update dispute vote counts
    (map-set disputes dispute-id
      (merge dispute
        {
          total-votes-approve: (if vote
            (+ (get total-votes-approve dispute) u1)
            (get total-votes-approve dispute)),
          total-votes-reject: (if vote
            (get total-votes-reject dispute)
            (+ (get total-votes-reject dispute) u1))
        }
      )
    )

    ;; Update oracle stats
    (map-set oracles tx-sender
      (merge oracle { total-reviews: (+ (get total-reviews oracle) u1) })
    )

    (ok true)
  )
)

;; Finalize a dispute based on oracle votes
(define-public (finalize-dispute (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (total-approve (get total-votes-approve dispute))
      (total-reject (get total-votes-reject dispute))
      (new-status (if (> total-approve total-reject) status-approved status-rejected))
    )
    ;; Check if dispute is still pending
    (asserts! (is-eq (get status dispute) status-pending) err-invalid-status)

    ;; Check if review period has passed
    (asserts! (>= stacks-block-height (+ (get created-at dispute) (var-get review-period)))
      err-invalid-status)

    ;; Update dispute status
    (map-set disputes dispute-id
      (merge dispute { status: new-status })
    )

    ;; If approved, update assessment history
    (if (is-eq new-status status-approved)
      (map-set assessment-history (get property-id dispute)
        {
          last-assessment: (get contested-assessment dispute),
          last-updated: stacks-block-height,
          dispute-count: (get dispute-count
            (default-to { last-assessment: u0, last-updated: u0, dispute-count: u0 }
            (map-get? assessment-history (get property-id dispute))))
        }
      )
      true
    )

    ;; Return stake to taxpayer if approved
    (if (is-eq new-status status-approved)
      (try! (as-contract (stx-transfer? (get stake-amount dispute) tx-sender (get taxpayer dispute))))
      true
    )

    (ok new-status)
  )
)

;; Deregister as oracle and withdraw stake
(define-public (deregister-oracle)
  (let
    (
      (oracle (unwrap! (map-get? oracles tx-sender) err-not-found))
    )
    ;; Mark oracle as inactive
    (map-set oracles tx-sender
      (merge oracle { active: false })
    )

    ;; Return stake
    (try! (as-contract (stx-transfer? (get stake-amount oracle) tx-sender tx-sender)))

    (ok true)
  )
)

;; Update minimum oracle stake (owner only)
(define-public (set-min-oracle-stake (new-stake uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-oracle-stake new-stake)
    (ok true)
  )
)

;; Update review period (owner only)
(define-public (set-review-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set review-period new-period)
    (ok true)
  )
)

;; read only functions
;;

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (ok (map-get? disputes dispute-id))
)

;; Get oracle details
(define-read-only (get-oracle (oracle-addr principal))
  (ok (map-get? oracles oracle-addr))
)

;; Get oracle vote on a dispute
(define-read-only (get-dispute-vote (dispute-id uint) (oracle-addr principal))
  (ok (map-get? dispute-votes { dispute-id: dispute-id, oracle: oracle-addr }))
)

;; Get assessment history for a property
(define-read-only (get-assessment-history (property-id (string-ascii 64)))
  (ok (map-get? assessment-history property-id))
)

;; Get current dispute nonce
(define-read-only (get-dispute-nonce)
  (ok (var-get dispute-nonce))
)

;; Get minimum oracle stake
(define-read-only (get-min-oracle-stake)
  (ok (var-get min-oracle-stake))
)

;; Get review period
(define-read-only (get-review-period)
  (ok (var-get review-period))
)

;; Check if address is an active oracle
(define-read-only (is-active-oracle (oracle-addr principal))
  (match (map-get? oracles oracle-addr)
    oracle (ok (get active oracle))
    (ok false)
  )
)

;; Get dispute result summary
(define-read-only (get-dispute-summary (dispute-id uint))
  (match (map-get? disputes dispute-id)
    dispute (ok {
      status: (get status dispute),
      total-votes: (+ (get total-votes-approve dispute) (get total-votes-reject dispute)),
      approve-votes: (get total-votes-approve dispute),
      reject-votes: (get total-votes-reject dispute),
      result: (if (> (get total-votes-approve dispute) (get total-votes-reject dispute))
        "approved" "rejected")
    })
    err-not-found
  )
)

;; private functions
;;

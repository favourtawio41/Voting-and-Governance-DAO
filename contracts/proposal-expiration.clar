(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u401))
(define-constant ERR_PROPOSAL_STILL_ACTIVE (err u402))
(define-constant ERR_PROPOSAL_ALREADY_EXPIRED (err u403))
(define-constant ERR_PROPOSAL_EXECUTED (err u404))
(define-constant ERR_CANNOT_EXPIRE (err u405))

(define-constant EXPIRATION_GRACE_PERIOD u288)
(define-constant MAX_EXPIRED_CACHE u50)

(define-data-var expired-proposal-count uint u0)
(define-data-var total-cleanups uint u0)

(define-map expired-proposals
  uint
  {
    expired-at: uint,
    expired-by: principal,
    reason: (string-ascii 50),
    had-votes: bool
  }
)

(define-map expired-index
  uint
  uint
)

(define-map proposer-expired-count
  principal
  uint
)

(define-public (expire-proposal (proposal-id uint) (reason (string-ascii 50)))
  (let (
    (proposal (unwrap! (contract-call? .Voting-Governance-DAO get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (proposal-status (unwrap! (contract-call? .Voting-Governance-DAO get-proposal-status proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (current-height stacks-block-height)
    (grace-end (+ (get end-block proposal) EXPIRATION_GRACE_PERIOD))
  )
    (asserts! (> current-height grace-end) ERR_PROPOSAL_STILL_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_EXECUTED)
    (asserts! (is-none (map-get? expired-proposals proposal-id)) ERR_PROPOSAL_ALREADY_EXPIRED)
    (asserts! (not (get passed proposal-status)) ERR_CANNOT_EXPIRE)
    
    (let ((had-activity (> (get total-votes proposal-status) u0)))
      (map-set expired-proposals proposal-id {
        expired-at: current-height,
        expired-by: tx-sender,
        reason: reason,
        had-votes: had-activity
      })
      
      (let ((current-count (var-get expired-proposal-count)))
        (map-set expired-index current-count proposal-id)
        (var-set expired-proposal-count (+ current-count u1))
      )
      
      (let ((proposer (get proposer proposal)))
        (map-set proposer-expired-count proposer
          (+ (default-to u0 (map-get? proposer-expired-count proposer)) u1))
      )
      
      (ok true)
    )
  )
)

(define-public (batch-expire (proposal-ids (list 10 uint)) (reason (string-ascii 50)))
  (begin
    (fold expire-proposal-helper proposal-ids (ok u0))
  )
)

(define-private (expire-proposal-helper (proposal-id uint) (prev-result (response uint uint)))
  (match prev-result
    count (match (expire-proposal proposal-id "batch-cleanup")
            success (ok (+ count u1))
            error (ok count))
    error (err error)
  )
)

(define-read-only (is-proposal-expired (proposal-id uint))
  (is-some (map-get? expired-proposals proposal-id))
)

(define-read-only (get-expiration-info (proposal-id uint))
  (map-get? expired-proposals proposal-id)
)

(define-read-only (get-proposer-expired-count (proposer principal))
  (default-to u0 (map-get? proposer-expired-count proposer))
)

(define-read-only (get-expiration-stats)
  {
    total-expired: (var-get expired-proposal-count),
    total-cleanups: (var-get total-cleanups)
  }
)

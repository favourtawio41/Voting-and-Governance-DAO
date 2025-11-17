(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_GUARDIAN_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_PAUSED (err u202))
(define-constant ERR_NOT_PAUSED (err u203))
(define-constant ERR_INVALID_GUARDIAN_COUNT (err u204))
(define-constant ERR_GUARDIAN_EXISTS (err u205))

(define-constant MAX_GUARDIANS u5)
(define-constant PAUSE_DURATION u2880)
(define-constant GUARDIAN_CONSENSUS_THRESHOLD u2)

(define-data-var is-paused bool false)
(define-data-var pause-end-block uint u0)
(define-data-var guardian-count uint u0)

(define-map guardians
  principal
  { active: bool, added-at: uint }
)

(define-map guardian-list
  uint
  principal
)

(define-map pause-votes
  principal
  { voted: bool, block-height: uint }
)

(define-public (initialize-guardians (initial-guardians (list 5 principal)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= (len initial-guardians) MAX_GUARDIANS) ERR_INVALID_GUARDIAN_COUNT)
    (fold add-guardian-helper initial-guardians (ok true))
  )
)

(define-private (add-guardian-helper (guardian principal) (prev-result (response bool uint)))
  (match prev-result
    success (add-guardian guardian)
    error (err error)
  )
)

(define-public (add-guardian (guardian principal))
  (let ((current-count (var-get guardian-count)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< current-count MAX_GUARDIANS) ERR_INVALID_GUARDIAN_COUNT)
    (asserts! (is-none (map-get? guardians guardian)) ERR_GUARDIAN_EXISTS)
    (map-set guardians guardian { active: true, added-at: stacks-block-height })
    (map-set guardian-list current-count guardian)
    (var-set guardian-count (+ current-count u1))
    (ok true)
  )
)

(define-public (emergency-pause)
  (let ((guardian-data (unwrap! (map-get? guardians tx-sender) ERR_GUARDIAN_NOT_FOUND)))
    (asserts! (get active guardian-data) ERR_UNAUTHORIZED)
    (asserts! (not (var-get is-paused)) ERR_ALREADY_PAUSED)
    (map-set pause-votes tx-sender { voted: true, block-height: stacks-block-height })
    (let ((vote-count (count-pause-votes)))
      (if (>= vote-count GUARDIAN_CONSENSUS_THRESHOLD)
        (begin
          (var-set is-paused true)
          (var-set pause-end-block (+ stacks-block-height PAUSE_DURATION))
          (ok true)
        )
        (ok false)
      )
    )
  )
)

(define-public (resume-operations)
  (begin
    (asserts! (var-get is-paused) ERR_NOT_PAUSED)
    (asserts! (> stacks-block-height (var-get pause-end-block)) ERR_UNAUTHORIZED)
    (var-set is-paused false)
    (var-set pause-end-block u0)
    (clear-pause-votes)
    (ok true)
  )
)

(define-private (count-pause-votes)
  (fold count-vote-helper (list u0 u1 u2 u3 u4) u0)
)

(define-private (count-vote-helper (index uint) (count uint))
  (match (map-get? guardian-list index)
    guardian (if (default-to false (get voted (map-get? pause-votes guardian)))
               (+ count u1)
               count)
    count
  )
)

(define-private (clear-pause-votes)
  (fold clear-vote-helper (list u0 u1 u2 u3 u4) true)
)

(define-private (clear-vote-helper (index uint) (result bool))
  (match (map-get? guardian-list index)
    guardian (begin (map-delete pause-votes guardian) result)
    result
  )
)

(define-read-only (is-system-paused)
  (var-get is-paused)
)

(define-read-only (get-pause-status)
  {
    paused: (var-get is-paused),
    pause-end-block: (var-get pause-end-block),
    blocks-remaining: (if (var-get is-paused)
                        (if (> (var-get pause-end-block) stacks-block-height)
                          (- (var-get pause-end-block) stacks-block-height)
                          u0)
                        u0)
  }
)

(define-read-only (is-guardian (address principal))
  (default-to false (get active (map-get? guardians address)))
)

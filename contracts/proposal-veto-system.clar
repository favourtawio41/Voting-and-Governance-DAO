(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u301))
(define-constant ERR_VETO_WINDOW_EXPIRED (err u302))
(define-constant ERR_ALREADY_VETOED (err u303))
(define-constant ERR_GUARDIAN_NOT_FOUND (err u304))
(define-constant ERR_GUARDIAN_EXISTS (err u305))
(define-constant ERR_INVALID_REASON (err u306))
(define-constant ERR_PROPOSAL_NOT_VETOED (err u307))

(define-constant MAX_VETO_GUARDIANS u7)
(define-constant VETO_WINDOW_BLOCKS u720)
(define-constant VETO_DECAY_START_BLOCK u100000)
(define-constant VETO_DECAY_RATE u10)

(define-data-var veto-guardian-count uint u0)
(define-data-var veto-enabled bool true)

(define-map veto-guardians
  principal
  { active: bool, appointed-at: uint, vetos-issued: uint }
)

(define-map veto-guardian-list
  uint
  principal
)

(define-map proposal-vetoes
  uint
  {
    vetoed: bool,
    guardian: principal,
    veto-block: uint,
    reason: (string-ascii 200),
    challenge-count: uint
  }
)

(define-public (initialize-veto-guardians (guardians (list 7 principal)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (fold add-veto-guardian-helper guardians (ok true))
  )
)

(define-private (add-veto-guardian-helper (guardian principal) (prev-result (response bool uint)))
  (match prev-result
    success (add-veto-guardian guardian)
    error (err error)
  )
)

(define-public (add-veto-guardian (guardian principal))
  (let ((current-count (var-get veto-guardian-count)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< current-count MAX_VETO_GUARDIANS) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? veto-guardians guardian)) ERR_GUARDIAN_EXISTS)
    (map-set veto-guardians guardian {
      active: true,
      appointed-at: stacks-block-height,
      vetos-issued: u0
    })
    (map-set veto-guardian-list current-count guardian)
    (var-set veto-guardian-count (+ current-count u1))
    (ok true)
  )
)

(define-public (veto-proposal (proposal-id uint) (reason (string-ascii 200)))
  (let (
    (guardian-data (unwrap! (map-get? veto-guardians tx-sender) ERR_GUARDIAN_NOT_FOUND))
    (proposal (unwrap! (contract-call? .Voting-Governance-DAO get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (current-height stacks-block-height)
    (veto-power (calculate-veto-power current-height))
  )
    (asserts! (get active guardian-data) ERR_UNAUTHORIZED)
    (asserts! (> (len reason) u10) ERR_INVALID_REASON)
    (asserts! (> veto-power u0) ERR_VETO_WINDOW_EXPIRED)
    (asserts! (<= (- current-height (get start-block proposal)) VETO_WINDOW_BLOCKS) ERR_VETO_WINDOW_EXPIRED)
    (asserts! (is-none (map-get? proposal-vetoes proposal-id)) ERR_ALREADY_VETOED)
    
    (map-set proposal-vetoes proposal-id {
      vetoed: true,
      guardian: tx-sender,
      veto-block: current-height,
      reason: reason,
      challenge-count: u0
    })
    
    (map-set veto-guardians tx-sender (merge guardian-data {
      vetos-issued: (+ (get vetos-issued guardian-data) u1)
    }))
    (ok true)
  )
)

(define-public (remove-veto-guardian (guardian principal))
  (let ((guardian-data (unwrap! (map-get? veto-guardians guardian) ERR_GUARDIAN_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set veto-guardians guardian (merge guardian-data { active: false }))
    (ok true)
  )
)

(define-read-only (is-proposal-vetoed (proposal-id uint))
  (default-to false (get vetoed (map-get? proposal-vetoes proposal-id)))
)

(define-read-only (get-veto-info (proposal-id uint))
  (map-get? proposal-vetoes proposal-id)
)

(define-read-only (get-veto-guardian (guardian principal))
  (map-get? veto-guardians guardian)
)

(define-read-only (calculate-veto-power (current-block uint))
  (if (< current-block VETO_DECAY_START_BLOCK)
    u100
    (let ((blocks-past-decay (- current-block VETO_DECAY_START_BLOCK)))
      (if (>= blocks-past-decay (* VETO_DECAY_RATE u10))
        u0
        (- u100 (/ (* blocks-past-decay u10) VETO_DECAY_RATE))
      )
    )
  )
)

(define-read-only (get-veto-system-status)
  {
    veto-enabled: (var-get veto-enabled),
    guardian-count: (var-get veto-guardian-count),
    current-veto-power: (calculate-veto-power stacks-block-height),
    decay-start-block: VETO_DECAY_START_BLOCK,
    veto-window: VETO_WINDOW_BLOCKS
  }
)

(define-read-only (is-veto-guardian (address principal))
  (default-to false (get active (map-get? veto-guardians address)))
)


(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_PROPOSAL_NOT_PASSED (err u106))
(define-constant ERR_INSUFFICIENT_BOND_TOKENS (err u120))
(define-constant ERR_BOND_NOT_FOUND (err u121))
(define-constant ERR_BOND_ALREADY_CLAIMED (err u122))
(define-constant ERR_PROPOSAL_STILL_ACTIVE (err u123))

(define-constant PROPOSAL_BOND_AMOUNT u200)
(define-constant BOND_FORFEITURE_DELAY u288)

(define-data-var dao-treasury uint u0)

(define-map proposal-bonds
  uint
  {
    proposer: principal,
    bond-amount: uint,
    returned: bool,
    forfeited: bool
  }
)

(define-map member-bonds
  principal
  uint
)

(define-public (create-bonded-proposal (title (string-ascii 100)) (description (string-ascii 500)) (proposal-type (string-ascii 20)))
  (let 
    (
      (proposer-tokens (contract-call? .Voting-Governance-DAO get-member-tokens tx-sender))
      (current-height stacks-block-height)
      (dao-stats (contract-call? .Voting-Governance-DAO get-dao-stats))
      (proposal-id (+ (get total-proposals dao-stats) u1))
    )
    (asserts! (>= proposer-tokens (+ u100 PROPOSAL_BOND_AMOUNT)) ERR_INSUFFICIENT_BOND_TOKENS)
    
    (try! (contract-call? .Voting-Governance-DAO delegate-tokens (as-contract tx-sender) PROPOSAL_BOND_AMOUNT))
    
    (map-set proposal-bonds proposal-id {
      proposer: tx-sender,
      bond-amount: PROPOSAL_BOND_AMOUNT,
      returned: false,
      forfeited: false
    })
    
    (map-set member-bonds tx-sender 
      (+ (default-to u0 (map-get? member-bonds tx-sender)) PROPOSAL_BOND_AMOUNT))
    
    (contract-call? .Voting-Governance-DAO create-proposal title description proposal-type)
  )
)

(define-public (claim-bond-return (proposal-id uint))
  (let 
    (
      (bond-data (unwrap! (map-get? proposal-bonds proposal-id) ERR_BOND_NOT_FOUND))
      (proposal-status (unwrap! (contract-call? .Voting-Governance-DAO get-proposal-status proposal-id) (err u404)))
    )
    (asserts! (is-eq tx-sender (get proposer bond-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get returned bond-data)) ERR_BOND_ALREADY_CLAIMED)
    (asserts! (not (get forfeited bond-data)) ERR_BOND_ALREADY_CLAIMED)
    (asserts! (get passed proposal-status) ERR_PROPOSAL_NOT_PASSED)
    (asserts! (get executed proposal-status) ERR_PROPOSAL_NOT_PASSED)
    
    (map-set proposal-bonds proposal-id (merge bond-data { returned: true }))
    
    (map-set member-bonds tx-sender 
      (- (default-to u0 (map-get? member-bonds tx-sender)) (get bond-amount bond-data)))
    
    (try! (contract-call? .Voting-Governance-DAO delegate-tokens tx-sender (get bond-amount bond-data)))
    (ok true)
  )
)

(define-public (forfeit-bond (proposal-id uint))
  (let 
    (
      (bond-data (unwrap! (map-get? proposal-bonds proposal-id) ERR_BOND_NOT_FOUND))
      (proposal (unwrap! (contract-call? .Voting-Governance-DAO get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (current-height stacks-block-height)
    )
    (asserts! (> current-height (+ (get end-block proposal) BOND_FORFEITURE_DELAY)) ERR_PROPOSAL_STILL_ACTIVE)
    (asserts! (not (get returned bond-data)) ERR_BOND_ALREADY_CLAIMED)
    (asserts! (not (get forfeited bond-data)) ERR_BOND_ALREADY_CLAIMED)
    
    (let ((proposal-status (unwrap-panic (contract-call? .Voting-Governance-DAO get-proposal-status proposal-id))))
      (asserts! (not (get passed proposal-status)) ERR_PROPOSAL_NOT_PASSED)
      
      (map-set proposal-bonds proposal-id (merge bond-data { forfeited: true }))
      (var-set dao-treasury (+ (var-get dao-treasury) (get bond-amount bond-data)))
      (ok true)
    )
  )
)

(define-read-only (get-bond-info (proposal-id uint))
  (map-get? proposal-bonds proposal-id)
)

(define-read-only (get-member-bonded-amount (member principal))
  (default-to u0 (map-get? member-bonds member))
)

(define-read-only (get-dao-treasury-balance)
  (var-get dao-treasury)
)

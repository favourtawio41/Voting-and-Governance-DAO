(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_PROPOSAL_EXPIRED (err u102))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_INSUFFICIENT_TOKENS (err u105))
(define-constant ERR_PROPOSAL_NOT_PASSED (err u106))
(define-constant ERR_PROPOSAL_ALREADY_EXECUTED (err u107))
(define-constant ERR_INVALID_VOTING_PERIOD (err u108))
(define-constant ERR_MEMBER_NOT_FOUND (err u109))
(define-constant ERR_MEMBER_ALREADY_EXISTS (err u110))

(define-constant ERR_INSUFFICIENT_REPUTATION (err u111))
(define-constant MIN_REPUTATION_FOR_PROPOSALS u50)
(define-constant SUCCESSFUL_PROPOSAL_POINTS u10)
(define-constant VOTE_PARTICIPATION_POINTS u2)
(define-constant REPUTATION_MULTIPLIER u100)


(define-constant VOTING_PERIOD u1440)
(define-constant QUORUM_THRESHOLD u51)
(define-constant MIN_PROPOSAL_TOKENS u100)
(define-constant EXECUTION_DELAY u144)

(define-data-var proposal-counter uint u0)
(define-data-var total-supply uint u1000000)

(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, tokens: uint }
)

(define-map members
  principal
  { tokens: uint, joined-at: uint, active: bool }
)

(define-map member-list
  uint
  principal
)

(define-data-var member-count uint u0)

(define-public (initialize-dao (initial-members (list 10 principal)) (token-amounts (list 10 uint)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (try! (add-members-batch initial-members token-amounts))
    (ok true)
  )
)

(define-private (add-members-batch (members-list (list 10 principal)) (amounts (list 10 uint)))
  (let ((zipped-data (zip members-list amounts)))
    (fold add-member-helper zipped-data (ok true))
  )
)

(define-private (add-member-helper (member-data { member: principal, amount: uint }) (prev-result (response bool uint)))
  (match prev-result
    success (add-member (get member member-data) (get amount member-data))
    error (err error)
  )
)

(define-private (zip (list-a (list 10 principal)) (list-b (list 10 uint)))
  (map create-member-data list-a list-b)
)

(define-private (create-member-data (member principal) (amount uint))
  { member: member, amount: amount }
)

(define-public (add-member (member principal) (token-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? members member)) ERR_MEMBER_ALREADY_EXISTS)
    (let ((current-count (var-get member-count)))
      (map-set members member {
        tokens: token-amount,
        joined-at: stacks-block-height,
        active: true
      })
      (map-set member-list current-count member)
      (var-set member-count (+ current-count u1))
      (ok true)
    )
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (proposal-type (string-ascii 20)))
  (let 
    (
      (proposer-tokens (get-member-tokens tx-sender))
      (current-height stacks-block-height)
      (proposal-id (+ (var-get proposal-counter) u1))
    )
    (asserts! (>= proposer-tokens MIN_PROPOSAL_TOKENS) ERR_INSUFFICIENT_TOKENS)
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: title,
      description: description,
      start-block: current-height,
      end-block: (+ current-height VOTING_PERIOD),
      yes-votes: u0,
      no-votes: u0,
      executed: false,
      proposal-type: proposal-type
    })
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote (proposal-id uint) (vote-choice bool))
  (let 
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (voter-tokens (get-member-tokens tx-sender))
      (current-height stacks-block-height)
    )
    (asserts! (> voter-tokens u0) ERR_INSUFFICIENT_TOKENS)
    (asserts! (>= current-height (get start-block proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (<= current-height (get end-block proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    
    (map-set votes { proposal-id: proposal-id, voter: tx-sender } {
      vote: vote-choice,
      tokens: voter-tokens
    })
    
    (if vote-choice
      (map-set proposals proposal-id (merge proposal {
        yes-votes: (+ (get yes-votes proposal) voter-tokens)
      }))
      (map-set proposals proposal-id (merge proposal {
        no-votes: (+ (get no-votes proposal) voter-tokens)
      }))
    )
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let 
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (current-height stacks-block-height)
      (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
      (quorum-met (>= (* total-votes u100) (* (var-get total-supply) QUORUM_THRESHOLD)))
      (proposal-passed (> (get yes-votes proposal) (get no-votes proposal)))
    )
    (asserts! (> current-height (+ (get end-block proposal) EXECUTION_DELAY)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_ALREADY_EXECUTED)
    (asserts! quorum-met ERR_PROPOSAL_NOT_PASSED)
    (asserts! proposal-passed ERR_PROPOSAL_NOT_PASSED)
    
    (map-set proposals proposal-id (merge proposal { executed: true }))
    (ok true)
  )
)

(define-public (delegate-tokens (to principal) (amount uint))
  (let 
    (
      (sender-tokens (get-member-tokens tx-sender))
      (recipient-tokens (get-member-tokens to))
    )
    (asserts! (>= sender-tokens amount) ERR_INSUFFICIENT_TOKENS)
    (asserts! (> recipient-tokens u0) ERR_MEMBER_NOT_FOUND)
    
    (unwrap! (update-member-tokens tx-sender (- sender-tokens amount)) (err u500))
    (unwrap! (update-member-tokens to (+ recipient-tokens amount)) (err u500))
    (ok true)
  )
)

(define-private (update-member-tokens (member principal) (new-amount uint))
  (let ((member-data (unwrap-panic (map-get? members member))))
    (map-set members member (merge member-data { tokens: new-amount }))
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-member (member principal))
  (map-get? members member)
)

(define-read-only (get-member-tokens (member principal))
  (default-to u0 (get tokens (map-get? members member)))
)

(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal 
    (let 
      (
        (current-height stacks-block-height)
        (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        (quorum-met (>= (* total-votes u100) (* (var-get total-supply) QUORUM_THRESHOLD)))
      )
      (some {
        active: (and (>= current-height (get start-block proposal)) 
                    (<= current-height (get end-block proposal))),
        passed: (and quorum-met (> (get yes-votes proposal) (get no-votes proposal))),
        executed: (get executed proposal),
        quorum-met: quorum-met,
        total-votes: total-votes
      })
    )
    none
  )
)

(define-read-only (get-dao-stats)
  {
    total-proposals: (var-get proposal-counter),
    total-members: (var-get member-count),
    total-supply: (var-get total-supply),
    quorum-threshold: QUORUM_THRESHOLD,
    voting-period: VOTING_PERIOD
  }
)

(define-read-only (get-active-proposals)
  (let ((current-height stacks-block-height))
    (filter is-proposal-active (list-proposals))
  )
)

(define-private (is-proposal-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (and (>= stacks-block-height (get start-block proposal))
                 (<= stacks-block-height (get end-block proposal)))
    false
  )
)

(define-private (list-proposals)
  (map create-proposal-id-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
)

(define-private (create-proposal-id-list (index uint))
  index
)

(define-public (update-member-status (member principal) (active bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
      (map-set members member (merge member-data { active: active }))
      (ok true)
    )
  )
)

(define-read-only (calculate-voting-power (member principal))
  (let 
    (
      (member-data (map-get? members member))
      (member-tokens (default-to u0 (get tokens member-data)))
      (total-tokens (var-get total-supply))
    )
    (if (> total-tokens u0)
      (/ (* member-tokens u100) total-tokens)
      u0
    )
  )
)

(define-map member-reputation
  principal
  {
    reputation-score: uint,
    proposals-created: uint,
    proposals-passed: uint,
    votes-cast: uint,
    last-activity: uint
  }
)

(define-private (initialize-reputation (member principal))
  (if (is-none (map-get? member-reputation member))
    (map-set member-reputation member {
      reputation-score: u100,
      proposals-created: u0,
      proposals-passed: u0,
      votes-cast: u0,
      last-activity: stacks-block-height
    })
    false
  )
)

(define-private (update-reputation-on-vote (voter principal))
  (let ((current-rep (default-to {
    reputation-score: u100,
    proposals-created: u0,
    proposals-passed: u0,
    votes-cast: u0,
    last-activity: u0
  } (map-get? member-reputation voter))))
    (map-set member-reputation voter {
      reputation-score: (+ (get reputation-score current-rep) VOTE_PARTICIPATION_POINTS),
      proposals-created: (get proposals-created current-rep),
      proposals-passed: (get proposals-passed current-rep),
      votes-cast: (+ (get votes-cast current-rep) u1),
      last-activity: stacks-block-height
    })
  )
)

(define-private (update-reputation-on-proposal (proposer principal) (success bool))
  (let ((current-rep (default-to {
    reputation-score: u100,
    proposals-created: u0,
    proposals-passed: u0,
    votes-cast: u0,
    last-activity: u0
  } (map-get? member-reputation proposer))))
    (map-set member-reputation proposer {
      reputation-score: (if success 
        (+ (get reputation-score current-rep) SUCCESSFUL_PROPOSAL_POINTS)
        (if (> (get reputation-score current-rep) u5)
          (- (get reputation-score current-rep) u5)
          u0)),
      proposals-created: (+ (get proposals-created current-rep) u1),
      proposals-passed: (if success 
        (+ (get proposals-passed current-rep) u1)
        (get proposals-passed current-rep)),
      votes-cast: (get votes-cast current-rep),
      last-activity: stacks-block-height
    })
  )
)

(define-read-only (get-member-reputation (member principal))
  (default-to {
    reputation-score: u100,
    proposals-created: u0,
    proposals-passed: u0,
    votes-cast: u0,
    last-activity: u0
  } (map-get? member-reputation member))
)

(define-read-only (calculate-reputation-weighted-vote (member principal))
  (let ((base-tokens (get-member-tokens member))
        (reputation-data (get-member-reputation member)))
    (/ (* base-tokens (+ REPUTATION_MULTIPLIER (get reputation-score reputation-data))) REPUTATION_MULTIPLIER)
  )
)

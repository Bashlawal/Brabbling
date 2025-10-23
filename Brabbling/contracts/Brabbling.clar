;; Brabbling - Film Production Funding Platform
;; A decentralized crowdfunding platform for film production with profit participation
;; Version: 1.0.0

;; ====================================================================================================
;; TRAITS
;; ====================================================================================================

(define-trait ft-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-balance (principal) (response uint uint))
  )
)

;; ====================================================================================================
;; CONSTANTS
;; ====================================================================================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u1000))
(define-constant ERR_CAMPAIGN_NOT_FOUND (err u1001))
(define-constant ERR_CAMPAIGN_ENDED (err u1002))
(define-constant ERR_CAMPAIGN_ACTIVE (err u1003))
(define-constant ERR_GOAL_NOT_REACHED (err u1004))
(define-constant ERR_ALREADY_FINALIZED (err u1005))
(define-constant ERR_INVALID_AMOUNT (err u1006))
(define-constant ERR_MILESTONE_NOT_FOUND (err u1007))
(define-constant ERR_MILESTONE_ALREADY_RELEASED (err u1008))
(define-constant ERR_INSUFFICIENT_VOTES (err u1009))
(define-constant ERR_ALREADY_VOTED (err u1010))
(define-constant ERR_NOT_INVESTOR (err u1011))
(define-constant ERR_INVALID_PERCENTAGE (err u1012))
(define-constant ERR_TRANSFER_FAILED (err u1013))
(define-constant ERR_REVENUE_ALREADY_DISTRIBUTED (err u1014))
(define-constant ERR_NO_REVENUE (err u1015))
(define-constant ERR_CAMPAIGN_NOT_FUNDED (err u1016))
(define-constant ERR_INVALID_MILESTONE (err u1017))
(define-constant ERR_WITHDRAWAL_FAILED (err u1018))
(define-constant ERR_INVALID_DURATION (err u1019))
(define-constant ERR_INVALID_GOAL (err u1020))

;; Campaign status
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_FUNDED u2)
(define-constant STATUS_FAILED u3)
(define-constant STATUS_COMPLETED u4)

;; Voting thresholds
(define-constant MILESTONE_APPROVAL_THRESHOLD u51) ;; 51% approval needed
(define-constant VOTE_DURATION u144) ;; ~24 hours in blocks

;; Platform fee (in basis points - 100 = 1%)
(define-constant PLATFORM_FEE_BPS u250) ;; 2.5%
(define-constant BASIS_POINTS u10000)

;; ====================================================================================================
;; DATA STORAGE
;; ====================================================================================================

;; Campaign counter
(define-data-var campaign-nonce uint u0)

;; Platform fees collected
(define-data-var total-platform-fees uint u0)

;; Campaign data structure
(define-map campaigns
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    funding-goal: uint,
    total-raised: uint,
    end-block: uint,
    profit-share-percentage: uint, ;; Percentage of profits shared with investors (basis points)
    status: uint,
    milestone-count: uint,
    revenue-distributed: uint,
    total-revenue: uint
  }
)

;; Investment tracking
(define-map investments
  { campaign-id: uint, investor: principal }
  { amount: uint, claimed-revenue: uint }
)

;; Total investment per campaign per investor
(define-map investor-totals
  uint
  { total-investors: uint, total-amount: uint }
)

;; Milestone structure
(define-map milestones
  { campaign-id: uint, milestone-id: uint }
  {
    description: (string-utf8 200),
    amount: uint,
    released: bool,
    vote-id: uint
  }
)

;; Milestone votes
(define-map milestone-votes
  { campaign-id: uint, milestone-id: uint, voter: principal }
  { approved: bool }
)

;; Milestone vote tallies
(define-map vote-tallies
  { campaign-id: uint, milestone-id: uint }
  {
    total-votes: uint,
    approval-votes: uint,
    vote-end-block: uint,
    finalized: bool
  }
)

;; Revenue distributions
(define-map revenue-rounds
  { campaign-id: uint, round: uint }
  {
    amount: uint,
    distributed: bool,
    timestamp: uint
  }
)

;; ====================================================================================================
;; PRIVATE FUNCTIONS
;; ====================================================================================================

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount PLATFORM_FEE_BPS) BASIS_POINTS)
)

(define-private (calculate-profit-share (total-raised uint) (investor-amount uint) (revenue uint) (profit-percentage uint))
  (let
    (
      (investor-share (/ (* investor-amount BASIS_POINTS) total-raised))
      (total-profit-pool (/ (* revenue profit-percentage) BASIS_POINTS))
    )
    (/ (* total-profit-pool investor-share) BASIS_POINTS)
  )
)

(define-private (is-campaign-creator (campaign-id uint) (caller principal))
  (match (map-get? campaigns campaign-id)
    campaign (is-eq (get creator campaign) caller)
    false
  )
)

(define-private (is-investor (campaign-id uint) (caller principal))
  (is-some (map-get? investments { campaign-id: campaign-id, investor: caller }))
)

(define-private (has-voted (campaign-id uint) (milestone-id uint) (voter principal))
  (is-some (map-get? milestone-votes { campaign-id: campaign-id, milestone-id: milestone-id, voter: voter }))
)

(define-private (get-investor-voting-power (campaign-id uint) (investor principal))
  (match (map-get? investments { campaign-id: campaign-id, investor: investor })
    investment (get amount investment)
    u0
  )
)

;; ====================================================================================================
;; PUBLIC FUNCTIONS - CAMPAIGN MANAGEMENT
;; ====================================================================================================

(define-public (create-campaign 
  (title (string-ascii 100))
  (description (string-utf8 500))
  (funding-goal uint)
  (duration uint)
  (profit-share-percentage uint))
  (let
    (
      (campaign-id (+ (var-get campaign-nonce) u1))
      (end-block (+ stacks-block-height duration))
    )
    ;; Validation
    (asserts! (> funding-goal u0) ERR_INVALID_GOAL)
    (asserts! (> duration u0) ERR_INVALID_DURATION)
    (asserts! (<= profit-share-percentage BASIS_POINTS) ERR_INVALID_PERCENTAGE)
    
    ;; Create campaign
    (map-set campaigns campaign-id {
      creator: tx-sender,
      title: title,
      description: description,
      funding-goal: funding-goal,
      total-raised: u0,
      end-block: end-block,
      profit-share-percentage: profit-share-percentage,
      status: STATUS_ACTIVE,
      milestone-count: u0,
      revenue-distributed: u0,
      total-revenue: u0
    })
    
    (var-set campaign-nonce campaign-id)
    (ok campaign-id)
  )
)

(define-public (invest (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (current-investment (default-to { amount: u0, claimed-revenue: u0 } 
        (map-get? investments { campaign-id: campaign-id, investor: tx-sender })))
      (new-total (+ (get total-raised campaign) amount))
      (platform-fee (calculate-platform-fee amount))
      (net-investment (- amount platform-fee))
    )
    ;; Validation
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-eq (get status campaign) STATUS_ACTIVE) ERR_CAMPAIGN_ENDED)
    (asserts! (<= stacks-block-height (get end-block campaign)) ERR_CAMPAIGN_ENDED)
    
    ;; Transfer funds
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update investment
    (map-set investments 
      { campaign-id: campaign-id, investor: tx-sender }
      { 
        amount: (+ (get amount current-investment) net-investment),
        claimed-revenue: u0
      }
    )
    
    ;; Update campaign
    (map-set campaigns campaign-id 
      (merge campaign { total-raised: (+ (get total-raised campaign) net-investment) })
    )
    
    ;; Update totals
    (match (map-get? investor-totals campaign-id)
      totals (map-set investor-totals campaign-id {
        total-investors: (get total-investors totals),
        total-amount: (+ (get total-amount totals) net-investment)
      })
      (map-set investor-totals campaign-id {
        total-investors: u1,
        total-amount: net-investment
      })
    )
    
    ;; Update platform fees
    (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
    
    (ok true)
  )
)

(define-public (finalize-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
    )
    ;; Validation
    (asserts! (is-eq (get status campaign) STATUS_ACTIVE) ERR_ALREADY_FINALIZED)
    (asserts! (> stacks-block-height (get end-block campaign)) ERR_CAMPAIGN_ACTIVE)
    
    ;; Update status based on funding
    (if (>= (get total-raised campaign) (get funding-goal campaign))
      (begin
        (map-set campaigns campaign-id (merge campaign { status: STATUS_FUNDED }))
        (ok { success: true, funded: true })
      )
      (begin
        (map-set campaigns campaign-id (merge campaign { status: STATUS_FAILED }))
        (ok { success: true, funded: false })
      )
    )
  )
)

(define-public (withdraw-failed-investment (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (investment (unwrap! (map-get? investments { campaign-id: campaign-id, investor: tx-sender }) 
        ERR_NOT_INVESTOR))
      (refund-amount (get amount investment))
    )
    ;; Validation
    (asserts! (is-eq (get status campaign) STATUS_FAILED) ERR_CAMPAIGN_NOT_FUNDED)
    (asserts! (> refund-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Remove investment record
    (map-delete investments { campaign-id: campaign-id, investor: tx-sender })
    
    ;; Refund investor
    (try! (as-contract (stx-transfer? refund-amount tx-sender (unwrap! (some tx-sender) ERR_TRANSFER_FAILED))))
    
    (ok refund-amount)
  )
)

;; ====================================================================================================
;; PUBLIC FUNCTIONS - MILESTONE MANAGEMENT
;; ====================================================================================================

(define-public (add-milestone 
  (campaign-id uint)
  (description (string-utf8 200))
  (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (milestone-id (+ (get milestone-count campaign) u1))
    )
    ;; Validation
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) STATUS_FUNDED) ERR_CAMPAIGN_NOT_FUNDED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Create milestone
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      {
        description: description,
        amount: amount,
        released: false,
        vote-id: u0
      }
    )
    
    ;; Update campaign
    (map-set campaigns campaign-id 
      (merge campaign { milestone-count: milestone-id })
    )
    
    (ok milestone-id)
  )
)

(define-public (initiate-milestone-vote (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) 
        ERR_MILESTONE_NOT_FOUND))
    )
    ;; Validation
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) STATUS_FUNDED) ERR_CAMPAIGN_NOT_FUNDED)
    (asserts! (not (get released milestone)) ERR_MILESTONE_ALREADY_RELEASED)
    
    ;; Initialize vote
    (map-set vote-tallies
      { campaign-id: campaign-id, milestone-id: milestone-id }
      {
        total-votes: u0,
        approval-votes: u0,
        vote-end-block: (+ stacks-block-height VOTE_DURATION),
        finalized: false
      }
    )
    
    (ok true)
  )
)

(define-public (vote-milestone (campaign-id uint) (milestone-id uint) (approve bool))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (vote-tally (unwrap! (map-get? vote-tallies { campaign-id: campaign-id, milestone-id: milestone-id }) 
        ERR_MILESTONE_NOT_FOUND))
      (voting-power (get-investor-voting-power campaign-id tx-sender))
    )
    ;; Validation
    (asserts! (is-investor campaign-id tx-sender) ERR_NOT_INVESTOR)
    (asserts! (not (has-voted campaign-id milestone-id tx-sender)) ERR_ALREADY_VOTED)
    (asserts! (<= stacks-block-height (get vote-end-block vote-tally)) ERR_CAMPAIGN_ENDED)
    (asserts! (> voting-power u0) ERR_INVALID_AMOUNT)
    
    ;; Record vote
    (map-set milestone-votes
      { campaign-id: campaign-id, milestone-id: milestone-id, voter: tx-sender }
      { approved: approve }
    )
    
    ;; Update tally
    (map-set vote-tallies
      { campaign-id: campaign-id, milestone-id: milestone-id }
      {
        total-votes: (+ (get total-votes vote-tally) voting-power),
        approval-votes: (if approve 
          (+ (get approval-votes vote-tally) voting-power) 
          (get approval-votes vote-tally)),
        vote-end-block: (get vote-end-block vote-tally),
        finalized: false
      }
    )
    
    (ok true)
  )
)

(define-public (finalize-milestone-vote (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) 
        ERR_MILESTONE_NOT_FOUND))
      (vote-tally (unwrap! (map-get? vote-tallies { campaign-id: campaign-id, milestone-id: milestone-id }) 
        ERR_MILESTONE_NOT_FOUND))
      (approval-percentage (if (> (get total-votes vote-tally) u0)
        (/ (* (get approval-votes vote-tally) u100) (get total-votes vote-tally))
        u0))
    )
    ;; Validation
    (asserts! (> stacks-block-height (get vote-end-block vote-tally)) ERR_CAMPAIGN_ACTIVE)
    (asserts! (not (get finalized vote-tally)) ERR_ALREADY_FINALIZED)
    
    ;; Mark vote as finalized
    (map-set vote-tallies
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge vote-tally { finalized: true })
    )
    
    ;; If approved, release funds
    (if (>= approval-percentage MILESTONE_APPROVAL_THRESHOLD)
      (begin
        (try! (release-milestone-funds campaign-id milestone-id))
        (ok { approved: true, percentage: approval-percentage })
      )
      (ok { approved: false, percentage: approval-percentage })
    )
  )
)

(define-private (release-milestone-funds (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) 
        ERR_MILESTONE_NOT_FOUND))
      (release-amount (get amount milestone))
    )
    ;; Mark milestone as released
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone { released: true })
    )
    
    ;; Transfer funds to creator
    (as-contract (stx-transfer? release-amount tx-sender (get creator campaign)))
  )
)

;; ====================================================================================================
;; PUBLIC FUNCTIONS - REVENUE DISTRIBUTION
;; ====================================================================================================

(define-public (deposit-revenue (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
    )
    ;; Validation
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq (get status campaign) STATUS_FUNDED) 
                  (is-eq (get status campaign) STATUS_COMPLETED)) ERR_CAMPAIGN_NOT_FUNDED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer revenue to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update campaign revenue
    (map-set campaigns campaign-id 
      (merge campaign { total-revenue: (+ (get total-revenue campaign) amount) })
    )
    
    (ok true)
  )
)

(define-public (claim-revenue (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
      (investment (unwrap! (map-get? investments { campaign-id: campaign-id, investor: tx-sender }) 
        ERR_NOT_INVESTOR))
      (total-revenue (get total-revenue campaign))
      (claimable-revenue (calculate-profit-share 
        (get total-raised campaign)
        (get amount investment)
        total-revenue
        (get profit-share-percentage campaign)))
      (already-claimed (get claimed-revenue investment))
      (to-claim (- claimable-revenue already-claimed))
    )
    ;; Validation
    (asserts! (> total-revenue u0) ERR_NO_REVENUE)
    (asserts! (> to-claim u0) ERR_INVALID_AMOUNT)
    
    ;; Update claimed amount
    (map-set investments
      { campaign-id: campaign-id, investor: tx-sender }
      (merge investment { claimed-revenue: claimable-revenue })
    )
    
    ;; Transfer revenue share
    (try! (as-contract (stx-transfer? to-claim tx-sender (unwrap! (some tx-sender) ERR_TRANSFER_FAILED))))
    
    (ok to-claim)
  )
)

(define-public (complete-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
    )
    ;; Validation
    (asserts! (is-campaign-creator campaign-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) STATUS_FUNDED) ERR_CAMPAIGN_NOT_FUNDED)
    
    ;; Mark as completed
    (map-set campaigns campaign-id 
      (merge campaign { status: STATUS_COMPLETED })
    )
    
    (ok true)
  )
)

;; ====================================================================================================
;; READ-ONLY FUNCTIONS
;; ====================================================================================================

(define-read-only (get-campaign (campaign-id uint))
  (ok (unwrap! (map-get? campaigns campaign-id) ERR_CAMPAIGN_NOT_FOUND))
)

(define-read-only (get-investment (campaign-id uint) (investor principal))
  (ok (unwrap! (map-get? investments { campaign-id: campaign-id, investor: investor }) 
    ERR_NOT_INVESTOR))
)

(define-read-only (get-milestone (campaign-id uint) (milestone-id uint))
  (ok (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) 
    ERR_MILESTONE_NOT_FOUND))
)

(define-read-only (get-vote-tally (campaign-id uint) (milestone-id uint))
  (ok (unwrap! (map-get? vote-tallies { campaign-id: campaign-id, milestone-id: milestone-id }) 
    ERR_MILESTONE_NOT_FOUND))
)

(define-read-only (get-claimable-revenue (campaign-id uint) (investor principal))
  (match (map-get? campaigns campaign-id)
    campaign (match (map-get? investments { campaign-id: campaign-id, investor: investor })
      investment (let
        (
          (total-revenue (get total-revenue campaign))
          (claimable (calculate-profit-share 
            (get total-raised campaign)
            (get amount investment)
            total-revenue
            (get profit-share-percentage campaign)))
          (already-claimed (get claimed-revenue investment))
        )
        (ok (- claimable already-claimed))
      )
      ERR_NOT_INVESTOR
    )
    ERR_CAMPAIGN_NOT_FOUND
  )
)

(define-read-only (get-campaign-stats (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign (match (map-get? investor-totals campaign-id)
      totals (ok {
        total-raised: (get total-raised campaign),
        funding-goal: (get funding-goal campaign),
        total-investors: (get total-investors totals),
        status: (get status campaign),
        progress-percentage: (/ (* (get total-raised campaign) u100) (get funding-goal campaign))
      })
      (ok {
        total-raised: (get total-raised campaign),
        funding-goal: (get funding-goal campaign),
        total-investors: u0,
        status: (get status campaign),
        progress-percentage: u0
      })
    )
    ERR_CAMPAIGN_NOT_FOUND
  )
)

(define-read-only (get-platform-fees)
  (ok (var-get total-platform-fees))
)

(define-read-only (get-campaign-nonce)
  (ok (var-get campaign-nonce))
)

;; ====================================================================================================
;; ADMIN FUNCTIONS
;; ====================================================================================================

(define-public (withdraw-platform-fees (recipient principal))
  (let
    (
      (fees (var-get total-platform-fees))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> fees u0) ERR_INVALID_AMOUNT)
    
    (var-set total-platform-fees u0)
    (try! (as-contract (stx-transfer? fees tx-sender recipient)))
    
    (ok fees)
  )
)
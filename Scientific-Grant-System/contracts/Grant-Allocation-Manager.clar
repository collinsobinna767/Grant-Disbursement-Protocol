;; Research Grant Protocol - Decentralized Peer-Reviewed Funding System
;; This smart contract implements a transparent, blockchain-based grant distribution platform
;; where researchers submit funding proposals that undergo rigorous peer review evaluation.
;; Approved proposals automatically receive fund disbursement based on collective reviewer assessments.

;; Administrator principal for contract governance
(define-constant contract-administrator tx-sender)

;; Text content validation limits
(define-constant maximum-proposal-title-length u200)
(define-constant maximum-proposal-description-length u2000)

;; Funding request boundaries in microSTX
(define-constant minimum-fundable-amount u1000000)
(define-constant maximum-fundable-amount u100000000000)
(define-constant treasury-capacity-limit u1000000000000)

;; Peer review process configuration
(define-constant blocks-for-review-period u144)
(define-constant minimum-reviews-required u3)
(define-constant maximum-evaluation-score u100)
(define-constant score-threshold-for-approval u70)

;; Access control error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-NOT-AUTHORIZED-EVALUATOR (err u111))

;; Proposal state error codes
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-ALREADY-EXISTS (err u105))
(define-constant ERR-PROPOSAL-ALREADY-EVALUATED (err u106))
(define-constant ERR-PROPOSAL-ALREADY-FUNDED (err u112))
(define-constant ERR-PROPOSAL-NOT-APPROVED (err u113))

;; Input validation error codes
(define-constant ERR-INVALID-PROPOSAL-TITLE (err u102))
(define-constant ERR-INVALID-PROPOSAL-DESCRIPTION (err u103))
(define-constant ERR-INVALID-FUNDING-AMOUNT (err u104))
(define-constant ERR-INVALID-SCORE (err u110))
(define-constant ERR-INVALID-EVALUATOR (err u117))

;; Review process error codes
(define-constant ERR-EVALUATION-PERIOD-NOT-ENDED (err u107))
(define-constant ERR-EVALUATION-PERIOD-ACTIVE (err u114))
(define-constant ERR-EVALUATOR-ALREADY-VOTED (err u109))
(define-constant ERR-INSUFFICIENT-EVALUATIONS (err u115))

;; Financial transaction error codes
(define-constant ERR-INSUFFICIENT-CONTRACT-BALANCE (err u108))
(define-constant ERR-CONTRACT-BALANCE-OVERFLOW (err u118))
(define-constant ERR-TRANSFER-FAILED (err u116))

;; Global state tracking proposal sequence and treasury metrics
(define-data-var proposal-id-counter uint u1)
(define-data-var cumulative-funds-disbursed uint u0)
(define-data-var treasury-available-balance uint u0)

;; Core storage for research proposals with evaluation metadata
(define-map research-proposals
    { proposal-id: uint }
    {
        title: (string-ascii 200),
        description: (string-ascii 2000),
        researcher-principal: principal,
        funding-amount-requested: uint,
        submission-block-height: uint,
        status: (string-ascii 20),
        total-score-accumulated: uint,
        review-count: uint,
        final-average-score: uint
    }
)

;; Individual reviewer evaluation records with scoring breakdown
(define-map evaluation-records
    { proposal-id: uint, evaluator-principal: principal }
    {
        technical-merit-score: uint,
        innovation-score: uint,
        feasibility-score: uint,
        impact-score: uint,
        weighted-composite-score: uint,
        evaluation-block-height: uint
    }
)

;; Registry of authorized peer reviewers with performance metrics
(define-map peer-reviewer-registry
    { evaluator-principal: principal }
    { 
        active-status: bool,
        total-reviews-completed: uint,
        reputation-score: uint
    }
)

;; Disbursement transaction history for funded proposals
(define-map grant-disbursements
    { proposal-id: uint }
    {
        amount-transferred: uint,
        disbursement-block-height: uint,
        transaction-hash: (optional (buff 32))
    }
)

;; Fetches complete proposal data including evaluation results
(define-read-only (get-proposal-details (proposal-id uint))
    (map-get? research-proposals { proposal-id: proposal-id })
)

;; Retrieves a specific reviewer's evaluation for a proposal
(define-read-only (get-evaluation-record (proposal-id uint) (evaluator-principal principal))
    (map-get? evaluation-records { proposal-id: proposal-id, evaluator-principal: evaluator-principal })
)

;; Verifies if an address has active reviewer authorization
(define-read-only (check-reviewer-authorization (evaluator-principal principal))
    (match (map-get? peer-reviewer-registry { evaluator-principal: evaluator-principal })
        reviewer-data (get active-status reviewer-data)
        false
    )
)

;; Returns comprehensive protocol statistics
(define-read-only (get-protocol-statistics)
    {
        next-proposal-id: (var-get proposal-id-counter),
        total-grants-distributed: (var-get cumulative-funds-disbursed),
        treasury-balance: (var-get treasury-available-balance)
    }
)

;; Retrieves disbursement information for a funded proposal
(define-read-only (get-disbursement-record (proposal-id uint))
    (map-get? grant-disbursements { proposal-id: proposal-id })
)

;; Checks if review period has concluded based on block progression
(define-read-only (has-review-period-ended (submission-block-height uint))
    (>= (- block-height submission-block-height) blocks-for-review-period)
)

;; Validates proposal title meets length constraints
(define-private (validate-title-length (title (string-ascii 200)))
    (and 
        (> (len title) u0)
        (<= (len title) maximum-proposal-title-length)
    )
)

;; Validates proposal description meets length constraints
(define-private (validate-description-length (description (string-ascii 2000)))
    (and 
        (> (len description) u0)
        (<= (len description) maximum-proposal-description-length)
    )
)

;; Validates funding request is within acceptable bounds
(define-private (validate-funding-bounds (funding-amount-requested uint))
    (and 
        (>= funding-amount-requested minimum-fundable-amount)
        (<= funding-amount-requested maximum-fundable-amount)
    )
)

;; Validates evaluation score does not exceed maximum
(define-private (validate-score-range (score uint))
    (<= score maximum-evaluation-score)
)

;; Validates evaluator principal is eligible
(define-private (validate-evaluator-eligibility (evaluator-principal principal))
    (and
        (not (is-eq evaluator-principal (as-contract tx-sender)))
        (not (is-eq evaluator-principal contract-administrator))
        true
    )
)

;; Validates treasury deposit won't exceed capacity
(define-private (validate-treasury-deposit (deposit-amount uint))
    (let 
        (
            (current-treasury-balance (var-get treasury-available-balance))
            (projected-balance (+ current-treasury-balance deposit-amount))
        )
        (and
            (> deposit-amount u0)
            (> projected-balance current-treasury-balance)
            (<= projected-balance treasury-capacity-limit)
        )
    )
)

;; Computes weighted average score from evaluation components
(define-private (compute-weighted-score (technical-merit-score uint) (innovation-score uint) (feasibility-score uint) (impact-score uint))
    (/ (+ (* technical-merit-score u25) (* innovation-score u30) (* feasibility-score u25) (* impact-score u20)) u100)
)

;; Creates a new research funding proposal for peer review
(define-public (create-research-proposal 
    (title (string-ascii 200)) 
    (description (string-ascii 2000)) 
    (funding-amount-requested uint))
    (let 
        (
            (current-proposal-id (var-get proposal-id-counter))
        )
        (asserts! (validate-title-length title) ERR-INVALID-PROPOSAL-TITLE)
        (asserts! (validate-description-length description) ERR-INVALID-PROPOSAL-DESCRIPTION)
        (asserts! (validate-funding-bounds funding-amount-requested) ERR-INVALID-FUNDING-AMOUNT)
        
        (map-set research-proposals
            { proposal-id: current-proposal-id }
            {
                title: title,
                description: description,
                researcher-principal: tx-sender,
                funding-amount-requested: funding-amount-requested,
                submission-block-height: block-height,
                status: "pending",
                total-score-accumulated: u0,
                review-count: u0,
                final-average-score: u0
            }
        )
        
        (var-set proposal-id-counter (+ current-proposal-id u1))
        
        (ok current-proposal-id)
    )
)

;; Submits a peer review evaluation with detailed scoring
(define-public (evaluate-proposal 
    (proposal-id uint) 
    (technical-merit-score uint) 
    (innovation-score uint) 
    (feasibility-score uint) 
    (impact-score uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (composite-score (compute-weighted-score technical-merit-score innovation-score feasibility-score impact-score))
        )
        (asserts! (check-reviewer-authorization tx-sender) ERR-NOT-AUTHORIZED-EVALUATOR)
        (asserts! (validate-score-range technical-merit-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-range innovation-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-range feasibility-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-range impact-score) ERR-INVALID-SCORE)
        (asserts! (is-none (get-evaluation-record proposal-id tx-sender)) ERR-EVALUATOR-ALREADY-VOTED)
        (asserts! (not (has-review-period-ended (get submission-block-height proposal-data))) ERR-EVALUATION-PERIOD-NOT-ENDED)
        
        (map-set evaluation-records
            { proposal-id: proposal-id, evaluator-principal: tx-sender }
            {
                technical-merit-score: technical-merit-score,
                innovation-score: innovation-score,
                feasibility-score: feasibility-score,
                impact-score: impact-score,
                weighted-composite-score: composite-score,
                evaluation-block-height: block-height
            }
        )
        
        (map-set research-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                total-score-accumulated: (+ (get total-score-accumulated proposal-data) composite-score),
                review-count: (+ (get review-count proposal-data) u1)
            })
        )
        
        (match (map-get? peer-reviewer-registry { evaluator-principal: tx-sender })
            reviewer-data
            (map-set peer-reviewer-registry
                { evaluator-principal: tx-sender }
                (merge reviewer-data {
                    total-reviews-completed: (+ (get total-reviews-completed reviewer-data) u1)
                })
            )
            false
        )
        
        (ok composite-score)
    )
)

;; Completes review process and determines proposal approval status
(define-public (finalize-proposal-evaluation (proposal-id uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (average-score (if (> (get review-count proposal-data) u0)
                           (/ (get total-score-accumulated proposal-data) (get review-count proposal-data))
                           u0))
            (approval-status (if (>= average-score score-threshold-for-approval) "approved" "rejected"))
        )
        (asserts! (has-review-period-ended (get submission-block-height proposal-data)) ERR-EVALUATION-PERIOD-ACTIVE)
        (asserts! (>= (get review-count proposal-data) minimum-reviews-required) ERR-INSUFFICIENT-EVALUATIONS)
        (asserts! (is-eq (get status proposal-data) "pending") ERR-PROPOSAL-ALREADY-EVALUATED)
        
        (map-set research-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                status: approval-status,
                final-average-score: average-score
            })
        )
        
        (ok { score: average-score, status: approval-status })
    )
)

;; Transfers approved grant funds to researcher
(define-public (transfer-approved-grant (proposal-id uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (grant-amount (get funding-amount-requested proposal-data))
        )
        (asserts! (is-eq (get status proposal-data) "approved") ERR-PROPOSAL-NOT-APPROVED)
        (asserts! (is-none (get-disbursement-record proposal-id)) ERR-PROPOSAL-ALREADY-FUNDED)
        (asserts! (>= (var-get treasury-available-balance) grant-amount) ERR-INSUFFICIENT-CONTRACT-BALANCE)
        
        (match (stx-transfer? grant-amount (as-contract tx-sender) (get researcher-principal proposal-data))
            success
            (begin
                (var-set treasury-available-balance (- (var-get treasury-available-balance) grant-amount))
                (var-set cumulative-funds-disbursed (+ (var-get cumulative-funds-disbursed) grant-amount))
                
                (map-set grant-disbursements
                    { proposal-id: proposal-id }
                    {
                        amount-transferred: grant-amount,
                        disbursement-block-height: block-height,
                        transaction-hash: none
                    }
                )
                
                (map-set research-proposals
                    { proposal-id: proposal-id }
                    (merge proposal-data { status: "funded" })
                )
                
                (ok grant-amount)
            )
            error ERR-TRANSFER-FAILED
        )
    )
)

;; Authorizes a new peer reviewer to evaluate proposals
(define-public (authorize-peer-reviewer (evaluator-principal principal))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-evaluator-eligibility evaluator-principal) ERR-INVALID-EVALUATOR)
        
        (map-set peer-reviewer-registry
            { evaluator-principal: evaluator-principal }
            {
                active-status: true,
                total-reviews-completed: u0,
                reputation-score: u50
            }
        )
        
        (ok true)
    )
)

;; Revokes peer reviewer authorization
(define-public (revoke-reviewer-authorization (evaluator-principal principal))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-evaluator-eligibility evaluator-principal) ERR-INVALID-EVALUATOR)
        
        (map-set peer-reviewer-registry
            { evaluator-principal: evaluator-principal }
            {
                active-status: false,
                total-reviews-completed: u0,
                reputation-score: u0
            }
        )
        
        (ok true)
    )
)

;; Deposits funds into contract treasury for grant distribution
(define-public (deposit-treasury-funds (deposit-amount uint))
    (begin
        (asserts! (validate-treasury-deposit deposit-amount) ERR-CONTRACT-BALANCE-OVERFLOW)
        
        (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
        (var-set treasury-available-balance (+ (var-get treasury-available-balance) deposit-amount))
        
        (ok (var-get treasury-available-balance))
    )
)
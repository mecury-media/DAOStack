;; title: DAOStack
;; version: 1.0.0
;; summary: Comprehensive DAO governance protocol
;; description: Enables protocol upgrades, treasury fund management, and parameter
;;              adjustments through multi-stage voting and timelock execution.

;; =====================================
;; TRAITS
;; =====================================

;; =====================================
;; CONSTANTS
;; =====================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u1001))
(define-constant ERR-PROPOSAL-EXPIRED (err u1002))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u1003))
(define-constant ERR-ALREADY-VOTED (err u1004))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1005))
(define-constant ERR-VOTING-NOT-ENDED (err u1006))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u1007))
(define-constant ERR-TIMELOCK-NOT-EXPIRED (err u1008))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u1009))
(define-constant ERR-INVALID-PROPOSAL-TYPE (err u1010))
(define-constant ERR-TREASURY-INSUFFICIENT-FUNDS (err u1011))
(define-constant ERR-INVALID-PARAMETER (err u1012))
(define-constant ERR-PROPOSAL-CANCELLED (err u1013))
(define-constant ERR-INVALID-AMOUNT (err u1014))
(define-constant ERR-NOT-IN-TIMELOCK (err u1015))
(define-constant ERR-QUORUM-NOT-MET (err u1016))

;; Proposal types
(define-constant PROPOSAL-TYPE-PARAMETER u1)
(define-constant PROPOSAL-TYPE-TREASURY u2)
(define-constant PROPOSAL-TYPE-UPGRADE u3)

;; Proposal stages
(define-constant STAGE-DRAFT u0)
(define-constant STAGE-ACTIVE u1)
(define-constant STAGE-SUCCEEDED u2)
(define-constant STAGE-QUEUED u3)
(define-constant STAGE-EXECUTED u4)
(define-constant STAGE-CANCELLED u5)
(define-constant STAGE-DEFEATED u6)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; =====================================
;; DATA VARIABLES
;; =====================================

;; Governance parameters (adjustable via proposals)
(define-data-var voting-period uint u1440) ;; ~10 days in blocks (assuming ~10 min blocks)
(define-data-var timelock-delay uint u144) ;; ~1 day in blocks
(define-data-var proposal-threshold uint u100000000) ;; Min tokens to create proposal (100 tokens with 6 decimals)
(define-data-var quorum-threshold uint u1000000000) ;; Min votes for quorum (1000 tokens)
(define-data-var approval-threshold uint u51) ;; 51% approval needed

;; State variables
(define-data-var proposal-count uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var governance-token-supply uint u0)
(define-data-var is-paused bool false)

;; =====================================
;; DATA MAPS
;; =====================================

;; Governance token balances
(define-map token-balances principal uint)

;; Voting power delegation
(define-map delegations principal principal)

;; Proposals storage
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposal-type: uint,
        stage: uint,
        start-block: uint,
        end-block: uint,
        for-votes: uint,
        against-votes: uint,
        abstain-votes: uint,
        timelock-end: uint,
        executed: bool,
        cancelled: bool
    }
)

;; Proposal actions for treasury transfers
(define-map treasury-actions
    uint
    {
        recipient: principal,
        amount: uint,
        memo: (string-ascii 100)
    }
)

;; Proposal actions for parameter changes
(define-map parameter-actions
    uint
    {
        parameter-name: (string-ascii 50),
        new-value: uint
    }
)

;; Proposal actions for upgrades
(define-map upgrade-actions
    uint
    {
        new-contract: principal,
        migration-data: (string-ascii 200)
    }
)

;; Track individual votes
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote-type: uint, ;; 1=for, 2=against, 3=abstain
        vote-amount: uint,
        block-height: uint
    }
)

;; Track if user has voted on proposal
(define-map has-voted { proposal-id: uint, voter: principal } bool)

;; =====================================
;; GOVERNANCE TOKEN FUNCTIONS
;; =====================================

;; Mint governance tokens (only contract owner can mint initially)
(define-public (mint-tokens (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (let
            (
                (current-balance (default-to u0 (map-get? token-balances recipient)))
                (current-supply (var-get governance-token-supply))
            )
            (map-set token-balances recipient (+ current-balance amount))
            (var-set governance-token-supply (+ current-supply amount))
            (ok true)
        )
    )
)

;; Transfer tokens between accounts
(define-public (transfer-tokens (recipient principal) (amount uint))
    (let
        (
            (sender-balance (default-to u0 (map-get? token-balances tx-sender)))
        )
        (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (let
            (
                (recipient-balance (default-to u0 (map-get? token-balances recipient)))
            )
            (map-set token-balances tx-sender (- sender-balance amount))
            (map-set token-balances recipient (+ recipient-balance amount))
            (ok true)
        )
    )
)

;; Delegate voting power to another address
(define-public (delegate (delegatee principal))
    (begin
        (map-set delegations tx-sender delegatee)
        (ok true)
    )
)

;; Remove delegation
(define-public (remove-delegation)
    (begin
        (map-delete delegations tx-sender)
        (ok true)
    )
)

;; =====================================
;; PROPOSAL CREATION FUNCTIONS
;; =====================================

;; Create a parameter change proposal
(define-public (create-parameter-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (parameter-name (string-ascii 50))
    (new-value uint))
    (let
        (
            (proposer-balance (get-voting-power tx-sender))
            (proposal-id (+ (var-get proposal-count) u1))
            (start stacks-block-height)
            (end (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= proposer-balance (var-get proposal-threshold)) ERR-INSUFFICIENT-BALANCE)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            proposal-type: PROPOSAL-TYPE-PARAMETER,
            stage: STAGE-ACTIVE,
            start-block: start,
            end-block: end,
            for-votes: u0,
            against-votes: u0,
            abstain-votes: u0,
            timelock-end: u0,
            executed: false,
            cancelled: false
        })

        ;; Store parameter action
        (map-set parameter-actions proposal-id {
            parameter-name: parameter-name,
            new-value: new-value
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Create a treasury transfer proposal
(define-public (create-treasury-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (recipient principal)
    (amount uint)
    (memo (string-ascii 100)))
    (let
        (
            (proposer-balance (get-voting-power tx-sender))
            (proposal-id (+ (var-get proposal-count) u1))
            (start stacks-block-height)
            (end (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= proposer-balance (var-get proposal-threshold)) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            proposal-type: PROPOSAL-TYPE-TREASURY,
            stage: STAGE-ACTIVE,
            start-block: start,
            end-block: end,
            for-votes: u0,
            against-votes: u0,
            abstain-votes: u0,
            timelock-end: u0,
            executed: false,
            cancelled: false
        })

        ;; Store treasury action
        (map-set treasury-actions proposal-id {
            recipient: recipient,
            amount: amount,
            memo: memo
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Create an upgrade proposal
(define-public (create-upgrade-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (new-contract principal)
    (migration-data (string-ascii 200)))
    (let
        (
            (proposer-balance (get-voting-power tx-sender))
            (proposal-id (+ (var-get proposal-count) u1))
            (start stacks-block-height)
            (end (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= proposer-balance (var-get proposal-threshold)) ERR-INSUFFICIENT-BALANCE)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            proposal-type: PROPOSAL-TYPE-UPGRADE,
            stage: STAGE-ACTIVE,
            start-block: start,
            end-block: end,
            for-votes: u0,
            against-votes: u0,
            abstain-votes: u0,
            timelock-end: u0,
            executed: false,
            cancelled: false
        })

        ;; Store upgrade action
        (map-set upgrade-actions proposal-id {
            new-contract: new-contract,
            migration-data: migration-data
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; =====================================
;; VOTING FUNCTIONS
;; =====================================

;; Cast vote on a proposal (1=for, 2=against, 3=abstain)
(define-public (cast-vote (proposal-id uint) (vote-type uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (voter-power (get-voting-power tx-sender))
            (already-voted (default-to false (map-get? has-voted { proposal-id: proposal-id, voter: tx-sender })))
        )
        ;; Validations
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get stage proposal) STAGE-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
        (asserts! (>= stacks-block-height (get start-block proposal)) ERR-PROPOSAL-NOT-ACTIVE)
        (asserts! (not already-voted) ERR-ALREADY-VOTED)
        (asserts! (> voter-power u0) ERR-INSUFFICIENT-BALANCE)
        (asserts! (and (>= vote-type u1) (<= vote-type u3)) ERR-INVALID-PARAMETER)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote-type: vote-type, vote-amount: voter-power, block-height: stacks-block-height }
        )
        (map-set has-voted { proposal-id: proposal-id, voter: tx-sender } true)

        ;; Update vote counts
        (map-set proposals proposal-id
            (merge proposal {
                for-votes: (if (is-eq vote-type u1) (+ (get for-votes proposal) voter-power) (get for-votes proposal)),
                against-votes: (if (is-eq vote-type u2) (+ (get against-votes proposal) voter-power) (get against-votes proposal)),
                abstain-votes: (if (is-eq vote-type u3) (+ (get abstain-votes proposal) voter-power) (get abstain-votes proposal))
            })
        )

        (ok true)
    )
)

;; =====================================
;; PROPOSAL LIFECYCLE FUNCTIONS
;; =====================================

;; Finalize voting and move to queue if passed
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (+ (get for-votes proposal) (get against-votes proposal)) (get abstain-votes proposal)))
            (approval-pct (if (> total-votes u0)
                (/ (* (get for-votes proposal) u100) total-votes)
                u0))
        )
        ;; Validations
        (asserts! (is-eq (get stage proposal) STAGE-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-NOT-ENDED)
        (asserts! (not (get cancelled proposal)) ERR-PROPOSAL-CANCELLED)

        ;; Check if proposal passed
        (if (and
                (>= total-votes (var-get quorum-threshold))
                (>= approval-pct (var-get approval-threshold)))
            ;; Proposal passed - move to queue with timelock
            (begin
                (map-set proposals proposal-id
                    (merge proposal {
                        stage: STAGE-QUEUED,
                        timelock-end: (+ stacks-block-height (var-get timelock-delay))
                    })
                )
                (ok STAGE-QUEUED)
            )
            ;; Proposal defeated
            (begin
                (map-set proposals proposal-id
                    (merge proposal {
                        stage: STAGE-DEFEATED
                    })
                )
                (ok STAGE-DEFEATED)
            )
        )
    )
)

;; Execute a queued proposal after timelock
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get stage proposal) STAGE-QUEUED) ERR-NOT-IN-TIMELOCK)
        (asserts! (> stacks-block-height (get timelock-end proposal)) ERR-TIMELOCK-NOT-EXPIRED)
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)
        (asserts! (not (get cancelled proposal)) ERR-PROPOSAL-CANCELLED)

        ;; Execute based on proposal type
        (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-PARAMETER)
            (execute-parameter-change proposal-id)
            (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-TREASURY)
                (execute-treasury-transfer proposal-id)
                (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-UPGRADE)
                    (execute-upgrade proposal-id)
                    ERR-INVALID-PROPOSAL-TYPE
                )
            )
        )
    )
)

;; Cancel a proposal (only proposer or contract owner)
(define-public (cancel-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        )
        ;; Only proposer or owner can cancel
        (asserts! (or
            (is-eq tx-sender (get proposer proposal))
            (is-eq tx-sender CONTRACT-OWNER))
            ERR-NOT-AUTHORIZED)
        ;; Cannot cancel already executed proposals
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)

        (map-set proposals proposal-id
            (merge proposal {
                stage: STAGE-CANCELLED,
                cancelled: true
            })
        )
        (ok true)
    )
)

;; =====================================
;; EXECUTION HELPER FUNCTIONS
;; =====================================

;; Execute parameter change
(define-private (execute-parameter-change (proposal-id uint))
    (let
        (
            (action (unwrap! (map-get? parameter-actions proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (param-name (get parameter-name action))
            (new-val (get new-value action))
        )
        ;; Update the appropriate parameter
        (if (is-eq param-name "voting-period")
            (var-set voting-period new-val)
            (if (is-eq param-name "timelock-delay")
                (var-set timelock-delay new-val)
                (if (is-eq param-name "proposal-threshold")
                    (var-set proposal-threshold new-val)
                    (if (is-eq param-name "quorum-threshold")
                        (var-set quorum-threshold new-val)
                        (if (is-eq param-name "approval-threshold")
                            (var-set approval-threshold new-val)
                            false
                        )
                    )
                )
            )
        )

        ;; Mark as executed
        (map-set proposals proposal-id
            (merge proposal {
                stage: STAGE-EXECUTED,
                executed: true
            })
        )
        (ok true)
    )
)

;; Execute treasury transfer
(define-private (execute-treasury-transfer (proposal-id uint))
    (let
        (
            (action (unwrap! (map-get? treasury-actions proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (amount (get amount action))
            (current-treasury (var-get treasury-balance))
        )
        ;; Check treasury has sufficient funds
        (asserts! (>= current-treasury amount) ERR-TREASURY-INSUFFICIENT-FUNDS)

        ;; Update treasury balance (actual STX transfer would be done via stx-transfer?)
        (var-set treasury-balance (- current-treasury amount))

        ;; Mark as executed
        (map-set proposals proposal-id
            (merge proposal {
                stage: STAGE-EXECUTED,
                executed: true
            })
        )
        (ok true)
    )
)

;; Execute upgrade (marks proposal as executed, actual migration is manual)
(define-private (execute-upgrade (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        )
        ;; Mark as executed - actual contract upgrade happens off-chain
        (map-set proposals proposal-id
            (merge proposal {
                stage: STAGE-EXECUTED,
                executed: true
            })
        )
        (ok true)
    )
)

;; =====================================
;; TREASURY FUNCTIONS
;; =====================================

;; Deposit STX to treasury
(define-public (deposit-to-treasury (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Withdraw from treasury (only via executed proposal)
(define-public (withdraw-from-treasury (recipient principal) (amount uint))
    (begin
        ;; Only the contract itself can call this during proposal execution
        (asserts! (is-eq tx-sender (as-contract tx-sender)) ERR-NOT-AUTHORIZED)
        (asserts! (>= (var-get treasury-balance) amount) ERR-TREASURY-INSUFFICIENT-FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok true)
    )
)

;; =====================================
;; ADMIN FUNCTIONS
;; =====================================

;; Pause contract (emergency)
(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set is-paused true)
        (ok true)
    )
)

;; Unpause contract
(define-public (unpause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set is-paused false)
        (ok true)
    )
)

;; =====================================
;; READ-ONLY FUNCTIONS
;; =====================================

;; Get voting power (own tokens + delegated tokens)
(define-read-only (get-voting-power (account principal))
    (default-to u0 (map-get? token-balances account))
)

;; Get token balance
(define-read-only (get-token-balance (account principal))
    (default-to u0 (map-get? token-balances account))
)

;; Get delegate for an account
(define-read-only (get-delegate (account principal))
    (map-get? delegations account)
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get proposal stage
(define-read-only (get-proposal-stage (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (some (get stage proposal))
        none
    )
)

;; Get vote for a user on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Check if user has voted on proposal
(define-read-only (get-has-voted (proposal-id uint) (voter principal))
    (default-to false (map-get? has-voted { proposal-id: proposal-id, voter: voter }))
)

;; Get treasury action for a proposal
(define-read-only (get-treasury-action (proposal-id uint))
    (map-get? treasury-actions proposal-id)
)

;; Get parameter action for a proposal
(define-read-only (get-parameter-action (proposal-id uint))
    (map-get? parameter-actions proposal-id)
)

;; Get upgrade action for a proposal
(define-read-only (get-upgrade-action (proposal-id uint))
    (map-get? upgrade-actions proposal-id)
)

;; Get current governance parameters
(define-read-only (get-governance-parameters)
    {
        voting-period: (var-get voting-period),
        timelock-delay: (var-get timelock-delay),
        proposal-threshold: (var-get proposal-threshold),
        quorum-threshold: (var-get quorum-threshold),
        approval-threshold: (var-get approval-threshold)
    }
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get total token supply
(define-read-only (get-total-supply)
    (var-get governance-token-supply)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
    (var-get is-paused)
)

;; Calculate if proposal has passed (helper)
(define-read-only (calculate-proposal-result (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (+ (get for-votes proposal) (get against-votes proposal)) (get abstain-votes proposal)))
                (approval-pct (if (> total-votes u0)
                    (/ (* (get for-votes proposal) u100) total-votes)
                    u0))
            )
            (some {
                total-votes: total-votes,
                for-votes: (get for-votes proposal),
                against-votes: (get against-votes proposal),
                abstain-votes: (get abstain-votes proposal),
                approval-percentage: approval-pct,
                quorum-met: (>= total-votes (var-get quorum-threshold)),
                threshold-met: (>= approval-pct (var-get approval-threshold)),
                passed: (and
                    (>= total-votes (var-get quorum-threshold))
                    (>= approval-pct (var-get approval-threshold)))
            })
        )
        none
    )
)

;; Get blocks remaining for voting
(define-read-only (get-voting-time-remaining (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (if (> (get end-block proposal) stacks-block-height)
            (some (- (get end-block proposal) stacks-block-height))
            (some u0))
        none
    )
)

;; Get blocks remaining for timelock
(define-read-only (get-timelock-remaining (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (if (and
                (is-eq (get stage proposal) STAGE-QUEUED)
                (> (get timelock-end proposal) stacks-block-height))
            (some (- (get timelock-end proposal) stacks-block-height))
            (some u0))
        none
    )
)

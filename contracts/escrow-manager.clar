;; escrow-manager contract
;; Holds funds in escrow, releases upon milestone completion, and handles disputes

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-agreement-not-found (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-agreement-exists (err u105))
(define-constant err-invalid-milestone (err u106))
(define-constant err-milestone-not-submitted (err u107))
(define-constant err-already-completed (err u108))
(define-constant err-agreement-not-active (err u109))
(define-constant err-milestone-already-approved (err u110))
(define-constant err-invalid-status (err u111))

;; Agreement Status
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-disputed u3)
(define-constant status-cancelled u4)

;; Milestone Status
(define-constant milestone-pending u0)
(define-constant milestone-submitted u1)
(define-constant milestone-approved u2)
(define-constant milestone-rejected u3)

;; Data Variables
(define-data-var agreement-nonce uint u0)
(define-data-var total-escrow-amount uint u0)

;; Data Maps
(define-map agreements
    uint
    {
        client: principal,
        freelancer: principal,
        total-amount: uint,
        amount-deposited: uint,
        milestone-count: uint,
        completed-milestones: uint,
        status: uint,
        created-at: uint,
        deadline: uint,
        description: (string-ascii 200)
    }
)

(define-map milestones
    { agreement-id: uint, milestone-id: uint }
    {
        amount: uint,
        status: uint,
        submitted-at: (optional uint),
        approved-at: (optional uint),
        description: (string-ascii 200),
        deliverable-hash: (optional (buff 32))
    }
)

(define-map disputes
    uint
    {
        raised-by: principal,
        raised-at: uint,
        reason: (string-ascii 300),
        resolved: bool
    }
)

(define-map client-agreements
    { client: principal, index: uint }
    uint
)

(define-map client-agreement-count
    principal
    uint
)

(define-map freelancer-agreements
    { freelancer: principal, index: uint }
    uint
)

(define-map freelancer-agreement-count
    principal
    uint
)

;; Private Functions
(define-private (is-client (agreement-id uint) (caller principal))
    (match (map-get? agreements agreement-id)
        agreement-data (is-eq (get client agreement-data) caller)
        false
    )
)

(define-private (is-freelancer (agreement-id uint) (caller principal))
    (match (map-get? agreements agreement-id)
        agreement-data (is-eq (get freelancer agreement-data) caller)
        false
    )
)

(define-private (is-party (agreement-id uint) (caller principal))
    (or
        (is-client agreement-id caller)
        (is-freelancer agreement-id caller)
    )
)

;; Public Functions

;; Create new escrow agreement
(define-public (create-agreement
    (freelancer principal)
    (total-amount uint)
    (milestone-count uint)
    (deadline uint)
    (description (string-ascii 200))
)
    (let
        (
            (agreement-id (var-get agreement-nonce))
            (client-count (default-to u0 (map-get? client-agreement-count tx-sender)))
            (freelancer-count (default-to u0 (map-get? freelancer-agreement-count freelancer)))
        )
        (asserts! (> total-amount u0) err-invalid-amount)
        (asserts! (> milestone-count u0) err-invalid-milestone)
        (asserts! (> deadline stacks-block-height) err-invalid-status)
        
        (map-set agreements agreement-id {
            client: tx-sender,
            freelancer: freelancer,
            total-amount: total-amount,
            amount-deposited: u0,
            milestone-count: milestone-count,
            completed-milestones: u0,
            status: status-pending,
            created-at: stacks-block-height,
            deadline: deadline,
            description: description
        })
        
        ;; Update client mapping
        (map-set client-agreements
            { client: tx-sender, index: client-count }
            agreement-id
        )
        (map-set client-agreement-count tx-sender (+ client-count u1))
        
        ;; Update freelancer mapping
        (map-set freelancer-agreements
            { freelancer: freelancer, index: freelancer-count }
            agreement-id
        )
        (map-set freelancer-agreement-count freelancer (+ freelancer-count u1))
        
        (var-set agreement-nonce (+ agreement-id u1))
        (ok agreement-id)
    )
)

;; Deposit funds into escrow
(define-public (deposit-funds (agreement-id uint) (amount uint))
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
        )
        (asserts! (is-client agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status agreement) status-pending) err-invalid-status)
        (asserts! (>= amount (get total-amount agreement)) err-invalid-amount)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update agreement
        (map-set agreements agreement-id (merge agreement {
            amount-deposited: amount,
            status: status-active
        }))
        
        (var-set total-escrow-amount (+ (var-get total-escrow-amount) amount))
        (ok true)
    )
)

;; Create milestone
(define-public (create-milestone
    (agreement-id uint)
    (milestone-id uint)
    (amount uint)
    (description (string-ascii 200))
)
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
        )
        (asserts! (is-client agreement-id tx-sender) err-not-authorized)
        (asserts! (< milestone-id (get milestone-count agreement)) err-invalid-milestone)
        
        (map-set milestones
            { agreement-id: agreement-id, milestone-id: milestone-id }
            {
                amount: amount,
                status: milestone-pending,
                submitted-at: none,
                approved-at: none,
                description: description,
                deliverable-hash: none
            }
        )
        (ok true)
    )
)

;; Submit milestone for approval
(define-public (submit-milestone
    (agreement-id uint)
    (milestone-id uint)
    (deliverable-hash (buff 32))
)
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
            (milestone (unwrap! (map-get? milestones { agreement-id: agreement-id, milestone-id: milestone-id }) err-invalid-milestone))
        )
        (asserts! (is-freelancer agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status agreement) status-active) err-agreement-not-active)
        (asserts! (is-eq (get status milestone) milestone-pending) err-invalid-status)
        
        (map-set milestones
            { agreement-id: agreement-id, milestone-id: milestone-id }
            (merge milestone {
                status: milestone-submitted,
                submitted-at: (some stacks-block-height),
                deliverable-hash: (some deliverable-hash)
            })
        )
        (ok true)
    )
)

;; Approve milestone and release payment
(define-public (approve-milestone (agreement-id uint) (milestone-id uint))
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
            (milestone (unwrap! (map-get? milestones { agreement-id: agreement-id, milestone-id: milestone-id }) err-invalid-milestone))
        )
        (asserts! (is-client agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status milestone) milestone-submitted) err-milestone-not-submitted)
        
        ;; Release payment to freelancer
        (try! (as-contract (stx-transfer? (get amount milestone) tx-sender (get freelancer agreement))))
        
        ;; Update milestone
        (map-set milestones
            { agreement-id: agreement-id, milestone-id: milestone-id }
            (merge milestone {
                status: milestone-approved,
                approved-at: (some stacks-block-height)
            })
        )
        
        ;; Update agreement
        (let
            (
                (new-completed (+ (get completed-milestones agreement) u1))
            )
            (map-set agreements agreement-id (merge agreement {
                completed-milestones: new-completed,
                status: (if (is-eq new-completed (get milestone-count agreement))
                    status-completed
                    (get status agreement)
                )
            }))
        )
        
        (var-set total-escrow-amount (- (var-get total-escrow-amount) (get amount milestone)))
        (ok true)
    )
)

;; Reject milestone
(define-public (reject-milestone (agreement-id uint) (milestone-id uint))
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
            (milestone (unwrap! (map-get? milestones { agreement-id: agreement-id, milestone-id: milestone-id }) err-invalid-milestone))
        )
        (asserts! (is-client agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status milestone) milestone-submitted) err-milestone-not-submitted)
        
        (map-set milestones
            { agreement-id: agreement-id, milestone-id: milestone-id }
            (merge milestone {
                status: milestone-rejected,
                submitted-at: none,
                deliverable-hash: none
            })
        )
        (ok true)
    )
)

;; Raise dispute
(define-public (raise-dispute (agreement-id uint) (reason (string-ascii 300)))
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
        )
        (asserts! (is-party agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status agreement) status-active) err-agreement-not-active)
        
        (map-set disputes agreement-id {
            raised-by: tx-sender,
            raised-at: stacks-block-height,
            reason: reason,
            resolved: false
        })
        
        (map-set agreements agreement-id (merge agreement {
            status: status-disputed
        }))
        (ok true)
    )
)

;; Cancel agreement (only if pending)
(define-public (cancel-agreement (agreement-id uint))
    (let
        (
            (agreement (unwrap! (map-get? agreements agreement-id) err-agreement-not-found))
        )
        (asserts! (is-client agreement-id tx-sender) err-not-authorized)
        (asserts! (is-eq (get status agreement) status-pending) err-invalid-status)
        
        (map-set agreements agreement-id (merge agreement {
            status: status-cancelled
        }))
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-agreement (agreement-id uint))
    (map-get? agreements agreement-id)
)

(define-read-only (get-milestone (agreement-id uint) (milestone-id uint))
    (map-get? milestones { agreement-id: agreement-id, milestone-id: milestone-id })
)

(define-read-only (get-dispute (agreement-id uint))
    (map-get? disputes agreement-id)
)

(define-read-only (get-client-agreement (client principal) (index uint))
    (map-get? client-agreements { client: client, index: index })
)

(define-read-only (get-client-agreement-count (client principal))
    (ok (default-to u0 (map-get? client-agreement-count client)))
)

(define-read-only (get-freelancer-agreement (freelancer principal) (index uint))
    (map-get? freelancer-agreements { freelancer: freelancer, index: index })
)

(define-read-only (get-freelancer-agreement-count (freelancer principal))
    (ok (default-to u0 (map-get? freelancer-agreement-count freelancer)))
)

(define-read-only (get-total-agreements)
    (ok (var-get agreement-nonce))
)

(define-read-only (get-total-escrow-amount)
    (ok (var-get total-escrow-amount))
)
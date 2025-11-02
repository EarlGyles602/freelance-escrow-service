;; Escrow Manager Contract
;; Holds funds in escrow, releases upon milestone completion, and handles disputes

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-escrow-not-found (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-funded (err u104))
(define-constant err-not-funded (err u105))
(define-constant err-milestone-not-found (err u106))
(define-constant err-already-completed (err u107))
(define-constant err-not-client (err u108))
(define-constant err-not-freelancer (err u109))
(define-constant err-invalid-status (err u110))
(define-constant err-insufficient-balance (err u111))
(define-constant err-transfer-failed (err u112))

;; Escrow Status
(define-constant status-created u0)
(define-constant status-funded u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-disputed u4)
(define-constant status-cancelled u5)

;; Milestone Status
(define-constant milestone-pending u0)
(define-constant milestone-submitted u1)
(define-constant milestone-approved u2)
(define-constant milestone-rejected u3)

;; Data Variables
(define-data-var escrow-count uint u0)
(define-data-var total-escrowed uint u0)
(define-data-var total-released uint u0)

;; Data Maps
(define-map escrows
  uint
  {
    client: principal,
    freelancer: principal,
    total-amount: uint,
    amount-deposited: uint,
    amount-released: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: uint,
    created-at: uint,
    deadline: uint,
    disputed: bool
  }
)

(define-map milestones
  { escrow-id: uint, milestone-id: uint }
  {
    amount: uint,
    description: (string-ascii 200),
    status: uint,
    submitted-at: (optional uint),
    approved-at: (optional uint),
    deadline: uint
  }
)

(define-map disputes
  uint
  {
    raised-by: principal,
    reason: (string-ascii 500),
    raised-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 500))
  }
)

;; Private Functions

(define-private (is-client (escrow-id uint) (caller principal))
  (match (map-get? escrows escrow-id)
    escrow-data (is-eq (get client escrow-data) caller)
    false
  )
)

(define-private (is-freelancer (escrow-id uint) (caller principal))
  (match (map-get? escrows escrow-id)
    escrow-data (is-eq (get freelancer escrow-data) caller)
    false
  )
)

;; Public Functions

;; Create new escrow agreement
(define-public (create-escrow
  (freelancer principal)
  (total-amount uint)
  (milestone-count uint)
  (deadline uint)
)
  (let
    (
      (escrow-id (var-get escrow-count))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (> milestone-count u0) err-invalid-amount)
    (asserts! (> deadline stacks-block-height) err-invalid-amount)
    
    (map-set escrows escrow-id {
      client: tx-sender,
      freelancer: freelancer,
      total-amount: total-amount,
      amount-deposited: u0,
      amount-released: u0,
      milestone-count: milestone-count,
      completed-milestones: u0,
      status: status-created,
      created-at: stacks-block-height,
      deadline: deadline,
      disputed: false
    })
    
    (var-set escrow-count (+ escrow-id u1))
    (ok escrow-id)
  )
)

;; Deposit funds into escrow
(define-public (deposit-funds (escrow-id uint))
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (is-client escrow-id tx-sender) err-not-client)
        (asserts! (is-eq (get status escrow-data) status-created) err-already-funded)
        
        (let ((amount (get total-amount escrow-data)))
          (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
          
          (map-set escrows escrow-id
            (merge escrow-data {
              amount-deposited: amount,
              status: status-funded
            })
          )
          
          (var-set total-escrowed (+ (var-get total-escrowed) amount))
          (ok true)
        )
      )
    err-escrow-not-found
  )
)

;; Add milestone to escrow
(define-public (add-milestone
  (escrow-id uint)
  (milestone-id uint)
  (amount uint)
  (description (string-ascii 200))
  (deadline uint)
)
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (is-client escrow-id tx-sender) err-not-client)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (> deadline stacks-block-height) err-invalid-amount)
        
        (map-set milestones
          { escrow-id: escrow-id, milestone-id: milestone-id }
          {
            amount: amount,
            description: description,
            status: milestone-pending,
            submitted-at: none,
            approved-at: none,
            deadline: deadline
          }
        )
        
        (ok true)
      )
    err-escrow-not-found
  )
)

;; Submit milestone for review
(define-public (submit-milestone (escrow-id uint) (milestone-id uint))
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (is-freelancer escrow-id tx-sender) err-not-freelancer)
        
        (match (map-get? milestones { escrow-id: escrow-id, milestone-id: milestone-id })
          milestone-data
            (begin
              (asserts! (is-eq (get status milestone-data) milestone-pending) err-already-completed)
              
              (map-set milestones
                { escrow-id: escrow-id, milestone-id: milestone-id }
                (merge milestone-data {
                  status: milestone-submitted,
                  submitted-at: (some stacks-block-height)
                })
              )
              (ok true)
            )
          err-milestone-not-found
        )
      )
    err-escrow-not-found
  )
)

;; Approve milestone and release payment
(define-public (approve-milestone (escrow-id uint) (milestone-id uint))
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (is-client escrow-id tx-sender) err-not-client)
        (asserts! (is-eq (get status escrow-data) status-funded) err-not-funded)
        
        (match (map-get? milestones { escrow-id: escrow-id, milestone-id: milestone-id })
          milestone-data
            (begin
              (asserts! (is-eq (get status milestone-data) milestone-submitted) err-invalid-status)
              
              (let ((amount (get amount milestone-data)))
                ;; Release payment to freelancer
                (try! (as-contract (stx-transfer? amount tx-sender (get freelancer escrow-data))))
                
                ;; Update milestone status
                (map-set milestones
                  { escrow-id: escrow-id, milestone-id: milestone-id }
                  (merge milestone-data {
                    status: milestone-approved,
                    approved-at: (some stacks-block-height)
                  })
                )
                
                ;; Update escrow
                (let ((new-released (+ (get amount-released escrow-data) amount))
                      (new-completed (+ (get completed-milestones escrow-data) u1)))
                  (map-set escrows escrow-id
                    (merge escrow-data {
                      amount-released: new-released,
                      completed-milestones: new-completed,
                      status: (if (is-eq new-completed (get milestone-count escrow-data))
                                status-completed
                                status-funded)
                    })
                  )
                )
                
                (var-set total-released (+ (var-get total-released) amount))
                (ok true)
              )
            )
          err-milestone-not-found
        )
      )
    err-escrow-not-found
  )
)

;; Reject milestone
(define-public (reject-milestone (escrow-id uint) (milestone-id uint))
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (is-client escrow-id tx-sender) err-not-client)
        
        (match (map-get? milestones { escrow-id: escrow-id, milestone-id: milestone-id })
          milestone-data
            (begin
              (map-set milestones
                { escrow-id: escrow-id, milestone-id: milestone-id }
                (merge milestone-data { status: milestone-rejected })
              )
              (ok true)
            )
          err-milestone-not-found
        )
      )
    err-escrow-not-found
  )
)

;; Raise dispute
(define-public (raise-dispute (escrow-id uint) (reason (string-ascii 500)))
  (match (map-get? escrows escrow-id)
    escrow-data
      (begin
        (asserts! (or (is-client escrow-id tx-sender) (is-freelancer escrow-id tx-sender)) err-not-authorized)
        (asserts! (not (get disputed escrow-data)) err-invalid-status)
        
        (map-set disputes escrow-id {
          raised-by: tx-sender,
          reason: reason,
          raised-at: stacks-block-height,
          resolved: false,
          resolution: none
        })
        
        (map-set escrows escrow-id
          (merge escrow-data {
            status: status-disputed,
            disputed: true
          })
        )
        
        (ok true)
      )
    err-escrow-not-found
  )
)

;; Read-only Functions

(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows escrow-id)
)

(define-read-only (get-milestone (escrow-id uint) (milestone-id uint))
  (map-get? milestones { escrow-id: escrow-id, milestone-id: milestone-id })
)

(define-read-only (get-dispute (escrow-id uint))
  (map-get? disputes escrow-id)
)

(define-read-only (get-total-escrowed)
  (ok (var-get total-escrowed))
)

(define-read-only (get-total-released)
  (ok (var-get total-released))
)

(define-read-only (get-escrow-count)
  (ok (var-get escrow-count))
)

;; title: escrow-manager
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


;; Service Agreement Contract
;; A robust contract for managing service agreements with escrow and dispute resolution

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AGREEMENT (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_AGREEMENT_EXISTS (err u103))
(define-constant ERR_AGREEMENT_NOT_FOUND (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_PAYMENT_FAILED (err u106))
(define-constant ERR_DEADLINE_PASSED (err u107))
(define-constant ERR_DISPUTE_EXISTS (err u108))
(define-constant ERR_INVALID_INPUT (err u109))

;; Data Variables
(define-data-var next-agreement-id uint u1)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points
(define-data-var dispute-timeout uint u144) ;; ~24 hours in blocks

;; Agreement Status Constants
(define-constant STATUS_PENDING u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_COMPLETED u2)
(define-constant STATUS_CANCELLED u3)
(define-constant STATUS_DISPUTED u4)

;; Data Maps
(define-map agreements
  { agreement-id: uint }
  {
    client: principal,
    provider: principal,
    amount: uint,
    description: (string-ascii 500),
    deadline: uint,
    status: uint,
    created-at: uint,
    milestones-completed: uint,
    total-milestones: uint,
    dispute-raised-at: (optional uint)
  }
)

(define-map milestone-payments
  { agreement-id: uint, milestone: uint }
  { amount: uint, completed: bool, paid: bool }
)

(define-map disputes
  { agreement-id: uint }
  {
    raised-by: principal,
    reason: (string-ascii 500),
    raised-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 500))
  }
)

(define-map user-ratings
  { user: principal }
  { total-score: uint, rating-count: uint }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-rate)) u10000)
)

(define-private (is-agreement-owner (agreement-id uint) (user principal))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement (or (is-eq user (get client agreement)) (is-eq user (get provider agreement)))
    false
  )
)

(define-private (is-deadline-passed (deadline uint))
  (> block-height deadline)
)

(define-private (validate-agreement-id (agreement-id uint))
  (and (> agreement-id u0) (< agreement-id (var-get next-agreement-id)))
)

(define-private (validate-milestone (milestone uint) (total-milestones uint))
  (and (> milestone u0) (<= milestone total-milestones))
)

(define-private (sanitize-description (desc (string-ascii 500)))
  (if (> (len desc) u0) desc "No description provided")
)

(define-private (sanitize-reason (reason (string-ascii 500)))
  (if (> (len reason) u0) reason "No reason provided")
)

;; Public Functions

;; Create a new service agreement
(define-public (create-agreement 
  (provider principal) 
  (amount uint) 
  (description (string-ascii 500)) 
  (deadline uint)
  (total-milestones uint))
  (let (
    (agreement-id (var-get next-agreement-id))
    (milestone-amount (/ amount total-milestones))
    (clean-description (sanitize-description description))
  )
    (asserts! (> amount u0) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> deadline block-height) ERR_DEADLINE_PASSED)
    (asserts! (> total-milestones u0) ERR_INVALID_AGREEMENT)
    (asserts! (<= total-milestones u10) ERR_INVALID_AGREEMENT)
    (asserts! (not (is-eq tx-sender provider)) ERR_INVALID_AGREEMENT)
    (asserts! (> (len description) u0) ERR_INVALID_INPUT)
    
    ;; Transfer funds to contract (escrow)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Create agreement with validated agreement-id
    (map-set agreements
      { agreement-id: agreement-id }
      {
        client: tx-sender,
        provider: provider,
        amount: amount,
        description: clean-description,
        deadline: deadline,
        status: STATUS_PENDING,
        created-at: block-height,
        milestones-completed: u0,
        total-milestones: total-milestones,
        dispute-raised-at: none
      }
    )
    
    ;; Initialize milestones with validated agreement-id
    (and 
      (>= total-milestones u1) 
      (map-set milestone-payments { agreement-id: agreement-id, milestone: u1 } 
               { amount: milestone-amount, completed: false, paid: false })
    )
    (and 
      (>= total-milestones u2) 
      (map-set milestone-payments { agreement-id: agreement-id, milestone: u2 } 
               { amount: milestone-amount, completed: false, paid: false })
    )
    (and 
      (>= total-milestones u3) 
      (map-set milestone-payments { agreement-id: agreement-id, milestone: u3 } 
               { amount: milestone-amount, completed: false, paid: false })
    )
    (and 
      (>= total-milestones u4) 
      (map-set milestone-payments { agreement-id: agreement-id, milestone: u4 } 
               { amount: milestone-amount, completed: false, paid: false })
    )
    (and 
      (>= total-milestones u5) 
      (map-set milestone-payments { agreement-id: agreement-id, milestone: u5 } 
               { amount: milestone-amount, completed: false, paid: false })
    )
    
    (var-set next-agreement-id (+ agreement-id u1))
    (print { event: "agreement-created", agreement-id: agreement-id, client: tx-sender, provider: provider })
    (ok agreement-id)
  )
)

;; Accept agreement (provider accepts)
(define-public (accept-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get provider agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS_PENDING) ERR_INVALID_STATUS)
    
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: STATUS_ACTIVE })
    )
    
    (print { event: "agreement-accepted", agreement-id: agreement-id })
    (ok true)
  )
)

;; Complete milestone
(define-public (complete-milestone (agreement-id uint) (milestone uint))
  (let (
    (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (milestone-data (unwrap! (map-get? milestone-payments { agreement-id: agreement-id, milestone: milestone }) ERR_INVALID_AGREEMENT))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (validate-milestone milestone (get total-milestones agreement)) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get provider agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS_ACTIVE) ERR_INVALID_STATUS)
    (asserts! (not (get completed milestone-data)) ERR_INVALID_STATUS)
    
    ;; Mark milestone as completed
    (map-set milestone-payments
      { agreement-id: agreement-id, milestone: milestone }
      (merge milestone-data { completed: true })
    )
    
    (let ((new-completed (+ (get milestones-completed agreement) u1)))
      (map-set agreements
        { agreement-id: agreement-id }
        (merge agreement { milestones-completed: new-completed })
      )
      
      ;; If all milestones completed, mark agreement as completed
      (if (is-eq new-completed (get total-milestones agreement))
        (map-set agreements
          { agreement-id: agreement-id }
          (merge agreement { status: STATUS_COMPLETED, milestones-completed: new-completed })
        )
        true
      )
    )
    
    (print { event: "milestone-completed", agreement-id: agreement-id, milestone: milestone })
    (ok true)
  )
)

;; Release payment for milestone (client approves)
(define-public (release-milestone-payment (agreement-id uint) (milestone uint))
  (let (
    (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (milestone-data (unwrap! (map-get? milestone-payments { agreement-id: agreement-id, milestone: milestone }) ERR_INVALID_AGREEMENT))
    (payment-amount (get amount milestone-data))
    (platform-fee (calculate-platform-fee payment-amount))
    (provider-payment (- payment-amount platform-fee))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (validate-milestone milestone (get total-milestones agreement)) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get client agreement)) ERR_UNAUTHORIZED)
    (asserts! (get completed milestone-data) ERR_INVALID_STATUS)
    (asserts! (not (get paid milestone-data)) ERR_INVALID_STATUS)
    
    ;; Transfer payment to provider
    (try! (as-contract (stx-transfer? provider-payment tx-sender (get provider agreement))))
    
    ;; Transfer platform fee to contract owner
    (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
    
    ;; Mark milestone as paid
    (map-set milestone-payments
      { agreement-id: agreement-id, milestone: milestone }
      (merge milestone-data { paid: true })
    )
    
    (print { event: "payment-released", agreement-id: agreement-id, milestone: milestone, amount: provider-payment })
    (ok true)
  )
)

;; Raise dispute
(define-public (raise-dispute (agreement-id uint) (reason (string-ascii 500)))
  (let (
    (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (clean-reason (sanitize-reason reason))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (> (len reason) u0) ERR_INVALID_INPUT)
    (asserts! (is-agreement-owner agreement-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS_ACTIVE) ERR_INVALID_STATUS)
    (asserts! (is-none (map-get? disputes { agreement-id: agreement-id })) ERR_DISPUTE_EXISTS)
    
    ;; Create dispute record
    (map-set disputes
      { agreement-id: agreement-id }
      {
        raised-by: tx-sender,
        reason: clean-reason,
        raised-at: block-height,
        resolved: false,
        resolution: none
      }
    )
    
    ;; Update agreement status
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: STATUS_DISPUTED, dispute-raised-at: (some block-height) })
    )
    
    (print { event: "dispute-raised", agreement-id: agreement-id, raised-by: tx-sender })
    (ok true)
  )
)

;; Resolve dispute (contract owner only)
(define-public (resolve-dispute (agreement-id uint) (resolution (string-ascii 500)) (refund-client bool))
  (let (
    (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (dispute (unwrap! (map-get? disputes { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (clean-resolution (if (> (len resolution) u0) resolution "Resolved by admin"))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS_DISPUTED) ERR_INVALID_STATUS)
    (asserts! (not (get resolved dispute)) ERR_INVALID_STATUS)
    
    ;; Handle refund if requested
    (if refund-client
      (try! (as-contract (stx-transfer? (get amount agreement) tx-sender (get client agreement))))
      (try! (as-contract (stx-transfer? (get amount agreement) tx-sender (get provider agreement))))
    )
    
    ;; Update dispute record
    (map-set disputes
      { agreement-id: agreement-id }
      (merge dispute { resolved: true, resolution: (some clean-resolution) })
    )
    
    ;; Update agreement status
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: (if refund-client STATUS_CANCELLED STATUS_COMPLETED) })
    )
    
    (print { event: "dispute-resolved", agreement-id: agreement-id, refund-client: refund-client })
    (ok true)
  )
)

;; Cancel agreement (only pending agreements by client)
(define-public (cancel-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get client agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS_PENDING) ERR_INVALID_STATUS)
    
    ;; Refund client
    (try! (as-contract (stx-transfer? (get amount agreement) tx-sender (get client agreement))))
    
    ;; Update status
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: STATUS_CANCELLED })
    )
    
    (print { event: "agreement-cancelled", agreement-id: agreement-id })
    (ok true)
  )
)

;; Auto-release payment after deadline (if milestone completed)
(define-public (auto-release-payment (agreement-id uint) (milestone uint))
  (let (
    (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (milestone-data (unwrap! (map-get? milestone-payments { agreement-id: agreement-id, milestone: milestone }) ERR_INVALID_AGREEMENT))
    (payment-amount (get amount milestone-data))
    (platform-fee (calculate-platform-fee payment-amount))
    (provider-payment (- payment-amount platform-fee))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (validate-milestone milestone (get total-milestones agreement)) ERR_INVALID_INPUT)
    (asserts! (get completed milestone-data) ERR_INVALID_STATUS)
    (asserts! (not (get paid milestone-data)) ERR_INVALID_STATUS)
    (asserts! (is-deadline-passed (get deadline agreement)) ERR_DEADLINE_PASSED)
    
    ;; Transfer payment to provider
    (try! (as-contract (stx-transfer? provider-payment tx-sender (get provider agreement))))
    
    ;; Transfer platform fee to contract owner
    (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
    
    ;; Mark milestone as paid
    (map-set milestone-payments
      { agreement-id: agreement-id, milestone: milestone }
      (merge milestone-data { paid: true })
    )
    
    (print { event: "auto-payment-released", agreement-id: agreement-id, milestone: milestone })
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-agreement (agreement-id uint))
  (if (validate-agreement-id agreement-id)
    (map-get? agreements { agreement-id: agreement-id })
    none
  )
)

(define-read-only (get-milestone (agreement-id uint) (milestone uint))
  (if (and (validate-agreement-id agreement-id) (> milestone u0))
    (map-get? milestone-payments { agreement-id: agreement-id, milestone: milestone })
    none
  )
)

(define-read-only (get-dispute (agreement-id uint))
  (if (validate-agreement-id agreement-id)
    (map-get? disputes { agreement-id: agreement-id })
    none
  )
)

(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

(define-read-only (get-next-agreement-id)
  (var-get next-agreement-id)
)

(define-read-only (calculate-fee (amount uint))
  (if (> amount u0)
    (calculate-platform-fee amount)
    u0
  )
)

;; Admin functions
(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR_INVALID_AGREEMENT)
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

(define-public (emergency-withdraw (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (try! (as-contract (stx-transfer? (get amount agreement) tx-sender CONTRACT_OWNER)))
    (ok true)
  )
)
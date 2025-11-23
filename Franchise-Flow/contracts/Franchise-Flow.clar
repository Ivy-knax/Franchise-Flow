;; FranchiseFlow - Franchisors lend creditworthiness to franchisees for expansion capital
;; Enhanced smart contract for franchise financing on Stacks blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-franchisor (err u101))
(define-constant err-not-franchisee (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-not-found (err u104))
(define-constant err-insufficient-credit (err u105))
(define-constant err-loan-active (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-loan-overdue (err u109))
(define-constant err-insufficient-funds (err u110))
(define-constant err-transfer-failed (err u111))
(define-constant err-max-loans-reached (err u112))
(define-constant err-dispute-exists (err u113))
(define-constant err-invalid-rating (err u114))

;; Data Variables
(define-data-var loan-id-nonce uint u0)
(define-data-var dispute-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee
(define-data-var total-platform-fees uint u0)
(define-data-var min-credit-score uint u50)
(define-data-var max-loans-per-franchisee uint u5)

;; Data Maps
;; Enhanced Franchisor registry
(define-map franchisors 
    principal 
    {
        credit-score: uint,
        total-lent: uint,
        total-repaid: uint,
        active-loans: uint,
        total-franchisees: uint,
        rating: uint, ;; Average rating from franchisees (0-100)
        total-ratings: uint,
        active: bool,
        joined-at: uint
    }
)

;; Enhanced Franchisee registry
(define-map franchisees
    principal
    {
        franchisor: principal,
        approved: bool,
        credit-limit: uint,
        total-borrowed: uint,
        total-repaid: uint,
        active-loans: uint,
        payment-history: uint, ;; Track on-time payments (0-100)
        joined-at: uint
    }
)

;; Enhanced Loan records
(define-map loans
    uint
    {
        franchisee: principal,
        franchisor: principal,
        amount: uint,
        credit-backed: uint,
        repaid: uint,
        interest-rate: uint, ;; Basis points (e.g., 500 = 5%)
        due-date: uint, ;; Block height
        created-at: uint,
        last-payment: uint,
        active: bool,
        defaulted: bool
    }
)

;; Collateral tracking
(define-map loan-collateral
    uint
    {
        collateral-amount: uint,
        collateral-type: (string-ascii 50),
        locked: bool
    }
)

;; Dispute system
(define-map disputes
    uint
    {
        loan-id: uint,
        initiator: principal,
        reason: (string-ascii 500),
        resolved: bool,
        resolution: (string-ascii 500),
        created-at: uint
    }
)

;; Payment schedule
(define-map payment-schedules
    uint
    {
        loan-id: uint,
        installment-amount: uint,
        frequency: uint, ;; Blocks between payments
        next-payment-due: uint
    }
)

;; Franchisor-Franchisee relationship history
(define-map relationship-history
    { franchisor: principal, franchisee: principal }
    {
        loans-count: uint,
        total-amount: uint,
        successful-repayments: uint,
        defaults: uint
    }
)

;; Referral system
(define-map referrals
    principal
    {
        referrer: principal,
        rewards-earned: uint
    }
)

;; Insurance pool
(define-map insurance-contributions
    principal
    {
        contributed: uint,
        claims-paid: uint
    }
)

;; Read-only functions

(define-read-only (get-franchisor (franchisor principal))
    (map-get? franchisors franchisor)
)

(define-read-only (get-franchisee (franchisee principal))
    (map-get? franchisees franchisee)
)

(define-read-only (get-loan (loan-id uint))
    (map-get? loans loan-id)
)

(define-read-only (get-loan-collateral (loan-id uint))
    (map-get? loan-collateral loan-id)
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

(define-read-only (get-payment-schedule (loan-id uint))
    (map-get? payment-schedules loan-id)
)

(define-read-only (get-relationship-history (franchisor principal) (franchisee principal))
    (map-get? relationship-history { franchisor: franchisor, franchisee: franchisee })
)

(define-read-only (get-current-loan-id)
    (ok (var-get loan-id-nonce))
)

(define-read-only (get-platform-fee-percentage)
    (ok (var-get platform-fee-percentage))
)

(define-read-only (get-total-platform-fees)
    (ok (var-get total-platform-fees))
)

(define-read-only (calculate-loan-interest (loan-id uint))
    (let ((loan-data (unwrap! (map-get? loans loan-id) err-not-found)))
        (ok (/ (* (get amount loan-data) (get interest-rate loan-data)) u10000))
    )
)

(define-read-only (is-loan-overdue (loan-id uint))
    (let ((loan-data (unwrap! (map-get? loans loan-id) err-not-found)))
        (ok (and (get active loan-data) (> stacks-block-height (get due-date loan-data))))
    )
)

(define-read-only (get-franchisee-credit-available (franchisee principal))
    (let ((franchisee-data (unwrap! (map-get? franchisees franchisee) err-not-franchisee)))
        (ok (- (get credit-limit franchisee-data) (get total-borrowed franchisee-data)))
    )
)

;; Public functions

;; Register as a franchisor with credit score
(define-public (register-franchisor (credit-score uint))
    (let ((existing (map-get? franchisors tx-sender)))
        (asserts! (is-none existing) err-already-exists)
        (asserts! (<= credit-score u100) err-invalid-amount)
        (ok (map-set franchisors tx-sender {
            credit-score: credit-score,
            total-lent: u0,
            total-repaid: u0,
            active-loans: u0,
            total-franchisees: u0,
            rating: u0,
            total-ratings: u0,
            active: true,
            joined-at: stacks-block-height
        }))
    )
)

;; Register franchisee under a franchisor with referral
(define-public (register-franchisee (franchisor principal) (referrer (optional principal)))
    (let (
        (franchisor-data (unwrap! (map-get? franchisors franchisor) err-not-franchisor))
        (existing (map-get? franchisees tx-sender))
    )
        (asserts! (is-none existing) err-already-exists)
        (asserts! (get active franchisor-data) err-not-franchisor)
        
        ;; Register franchisee
        (map-set franchisees tx-sender {
            franchisor: franchisor,
            approved: false,
            credit-limit: u0,
            total-borrowed: u0,
            total-repaid: u0,
            active-loans: u0,
            payment-history: u100,
            joined-at: stacks-block-height
        })
        
        ;; Update franchisor count
        (map-set franchisors franchisor 
            (merge franchisor-data { 
                total-franchisees: (+ (get total-franchisees franchisor-data) u1)
            })
        )
        
        ;; Handle referral if provided
        (match referrer ref-principal
            (map-set referrals tx-sender {
                referrer: ref-principal,
                rewards-earned: u0
            })
            true
        )
        (ok true)
    )
)

;; Franchisor approves franchisee with credit limit
(define-public (approve-franchisee (franchisee principal) (credit-limit uint))
    (let ((franchisee-data (unwrap! (map-get? franchisees franchisee) err-not-found)))
        (asserts! (is-eq tx-sender (get franchisor franchisee-data)) err-unauthorized)
        (ok (map-set franchisees franchisee 
            (merge franchisee-data { 
                approved: true,
                credit-limit: credit-limit
            })
        ))
    )
)

;; Request expansion loan with enhanced features
(define-public (request-loan (amount uint) (interest-rate uint) (duration-blocks uint) (collateral-amount uint) (collateral-type (string-ascii 50)))
    (let (
        (franchisee-data (unwrap! (map-get? franchisees tx-sender) err-not-franchisee))
        (franchisor (get franchisor franchisee-data))
        (franchisor-data (unwrap! (map-get? franchisors franchisor) err-not-franchisor))
        (credit-backed (/ (* amount (get credit-score franchisor-data)) u100))
        (new-loan-id (+ (var-get loan-id-nonce) u1))
        (available-credit (- (get credit-limit franchisee-data) (get total-borrowed franchisee-data)))
    )
        (asserts! (get approved franchisee-data) err-unauthorized)
        (asserts! (get active franchisor-data) err-not-franchisor)
        (asserts! (>= (get credit-score franchisor-data) (var-get min-credit-score)) err-insufficient-credit)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount available-credit) err-insufficient-credit)
        (asserts! (< (get active-loans franchisee-data) (var-get max-loans-per-franchisee)) err-max-loans-reached)
        
        ;; Create loan record
        (map-set loans new-loan-id {
            franchisee: tx-sender,
            franchisor: franchisor,
            amount: amount,
            credit-backed: credit-backed,
            repaid: u0,
            interest-rate: interest-rate,
            due-date: (+ stacks-block-height duration-blocks),
            created-at: stacks-block-height,
            last-payment: stacks-block-height,
            active: true,
            defaulted: false
        })
        
        ;; Add collateral
        (map-set loan-collateral new-loan-id {
            collateral-amount: collateral-amount,
            collateral-type: collateral-type,
            locked: true
        })
        
        ;; Update franchisor
        (map-set franchisors franchisor 
            (merge franchisor-data { 
                total-lent: (+ (get total-lent franchisor-data) amount),
                active-loans: (+ (get active-loans franchisor-data) u1)
            })
        )
        
        ;; Update franchisee
        (map-set franchisees tx-sender
            (merge franchisee-data {
                total-borrowed: (+ (get total-borrowed franchisee-data) amount),
                active-loans: (+ (get active-loans franchisee-data) u1)
            })
        )
        
        ;; Update relationship history
        (let ((history (default-to 
            { loans-count: u0, total-amount: u0, successful-repayments: u0, defaults: u0 }
            (map-get? relationship-history { franchisor: franchisor, franchisee: tx-sender })
        )))
            (map-set relationship-history { franchisor: franchisor, franchisee: tx-sender }
                (merge history {
                    loans-count: (+ (get loans-count history) u1),
                    total-amount: (+ (get total-amount history) amount)
                })
            )
        )
        
        ;; Increment loan ID
        (var-set loan-id-nonce new-loan-id)
        (ok new-loan-id)
    )
)

;; Repay loan with platform fee
(define-public (repay-loan (loan-id uint) (repayment-amount uint))
    (let (
        (loan-data (unwrap! (map-get? loans loan-id) err-not-found))
        (franchisee-data (unwrap! (map-get? franchisees tx-sender) err-not-franchisee))
        (franchisor-data (unwrap! (map-get? franchisors (get franchisor loan-data)) err-not-franchisor))
        (platform-fee (/ (* repayment-amount (var-get platform-fee-percentage)) u100))
        (net-repayment (- repayment-amount platform-fee))
    )
        (asserts! (is-eq tx-sender (get franchisee loan-data)) err-unauthorized)
        (asserts! (get active loan-data) err-not-found)
        (asserts! (> repayment-amount u0) err-invalid-amount)
        
        (let (
            (new-repaid (+ (get repaid loan-data) net-repayment))
            (total-due (+ (get amount loan-data) (unwrap-panic (calculate-loan-interest loan-id))))
        )
            ;; Update platform fees
            (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
            
            (if (>= new-repaid total-due)
                ;; Loan fully repaid
                (begin
                    (map-set loans loan-id 
                        (merge loan-data { 
                            repaid: total-due,
                            active: false,
                            last-payment: stacks-block-height
                        })
                    )
                    
                    ;; Release collateral
                    (match (map-get? loan-collateral loan-id)
                        collateral (map-set loan-collateral loan-id 
                            (merge collateral { locked: false }))
                        true
                    )
                    
                    ;; Update franchisee
                    (map-set franchisees tx-sender
                        (merge franchisee-data {
                            total-repaid: (+ (get total-repaid franchisee-data) total-due),
                            active-loans: (- (get active-loans franchisee-data) u1)
                        })
                    )
                    
                    ;; Update franchisor
                    (map-set franchisors (get franchisor loan-data)
                        (merge franchisor-data {
                            total-repaid: (+ (get total-repaid franchisor-data) total-due),
                            active-loans: (- (get active-loans franchisor-data) u1)
                        })
                    )
                    
                    ;; Update relationship history
                    (let ((history (unwrap-panic (map-get? relationship-history { 
                        franchisor: (get franchisor loan-data), 
                        franchisee: tx-sender 
                    }))))
                        (map-set relationship-history { 
                            franchisor: (get franchisor loan-data), 
                            franchisee: tx-sender 
                        }
                            (merge history {
                                successful-repayments: (+ (get successful-repayments history) u1)
                            })
                        )
                    )
                    (ok true)
                )
                ;; Partial repayment
                (begin
                    (map-set loans loan-id 
                        (merge loan-data { 
                            repaid: new-repaid,
                            last-payment: stacks-block-height
                        })
                    )
                    (ok true)
                )
            )
        )
    )
)

;; Set up payment schedule
(define-public (create-payment-schedule (loan-id uint) (installment-amount uint) (frequency uint))
    (let ((loan-data (unwrap! (map-get? loans loan-id) err-not-found)))
        (asserts! (is-eq tx-sender (get franchisee loan-data)) err-unauthorized)
        (ok (map-set payment-schedules loan-id {
            loan-id: loan-id,
            installment-amount: installment-amount,
            frequency: frequency,
            next-payment-due: (+ stacks-block-height frequency)
        }))
    )
)

;; Mark loan as defaulted
(define-public (mark-loan-default (loan-id uint))
    (let (
        (loan-data (unwrap! (map-get? loans loan-id) err-not-found))
        (franchisor-data (unwrap! (map-get? franchisors tx-sender) err-not-franchisor))
    )
        (asserts! (is-eq tx-sender (get franchisor loan-data)) err-unauthorized)
        (asserts! (> stacks-block-height (get due-date loan-data)) err-loan-active)
        (asserts! (get active loan-data) err-not-found)
        
        (map-set loans loan-id (merge loan-data { defaulted: true, active: false }))
        
        ;; Update relationship history
        (let ((history (unwrap-panic (map-get? relationship-history { 
            franchisor: tx-sender, 
            franchisee: (get franchisee loan-data)
        }))))
            (map-set relationship-history { 
                franchisor: tx-sender, 
                franchisee: (get franchisee loan-data)
            }
                (merge history {
                    defaults: (+ (get defaults history) u1)
                })
            )
        )
        (ok true)
    )
)

;; Create dispute
(define-public (create-dispute (loan-id uint) (reason (string-ascii 500)))
    (let (
        (loan-data (unwrap! (map-get? loans loan-id) err-not-found))
        (new-dispute-id (+ (var-get dispute-id-nonce) u1))
    )
        (asserts! (or 
            (is-eq tx-sender (get franchisee loan-data))
            (is-eq tx-sender (get franchisor loan-data))
        ) err-unauthorized)
        
        (map-set disputes new-dispute-id {
            loan-id: loan-id,
            initiator: tx-sender,
            reason: reason,
            resolved: false,
            resolution: "",
            created-at: stacks-block-height
        })
        
        (var-set dispute-id-nonce new-dispute-id)
        (ok new-dispute-id)
    )
)

;; Resolve dispute (contract owner only)
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 500)))
    (let ((dispute-data (unwrap! (map-get? disputes dispute-id) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set disputes dispute-id 
            (merge dispute-data {
                resolved: true,
                resolution: resolution
            })
        ))
    )
)

;; Rate franchisor
(define-public (rate-franchisor (rating uint))
    (let (
        (franchisee-data (unwrap! (map-get? franchisees tx-sender) err-not-franchisee))
        (franchisor (get franchisor franchisee-data))
        (franchisor-data (unwrap! (map-get? franchisors franchisor) err-not-franchisor))
    )
        (asserts! (<= rating u100) err-invalid-rating)
        (let (
            (new-total-ratings (+ (get total-ratings franchisor-data) u1))
            (new-rating (/ (+ (* (get rating franchisor-data) (get total-ratings franchisor-data)) rating) new-total-ratings))
        )
            (ok (map-set franchisors franchisor 
                (merge franchisor-data {
                    rating: new-rating,
                    total-ratings: new-total-ratings
                })
            ))
        )
    )
)

;; Contribute to insurance pool
(define-public (contribute-to-insurance (amount uint))
    (let ((existing (default-to { contributed: u0, claims-paid: u0 } (map-get? insurance-contributions tx-sender))))
        (ok (map-set insurance-contributions tx-sender
            (merge existing {
                contributed: (+ (get contributed existing) amount)
            })
        ))
    )
)

;; Update franchisor credit score
(define-public (update-credit-score (new-score uint))
    (let ((franchisor-data (unwrap! (map-get? franchisors tx-sender) err-not-franchisor)))
        (asserts! (<= new-score u100) err-invalid-amount)
        (ok (map-set franchisors tx-sender 
            (merge franchisor-data { credit-score: new-score })
        ))
    )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u10) err-invalid-amount) ;; Max 10%
        (ok (var-set platform-fee-percentage new-fee))
    )
)

;; Withdraw platform fees (owner only)
(define-public (withdraw-platform-fees (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= amount (var-get total-platform-fees)) err-insufficient-funds)
        (var-set total-platform-fees (- (var-get total-platform-fees) amount))
        (ok true)
    )
)

;; Deactivate franchisor
(define-public (deactivate-franchisor)
    (let ((franchisor-data (unwrap! (map-get? franchisors tx-sender) err-not-franchisor)))
        (asserts! (is-eq (get active-loans franchisor-data) u0) err-loan-active)
        (ok (map-set franchisors tx-sender 
            (merge franchisor-data { active: false })
        ))
    )
)
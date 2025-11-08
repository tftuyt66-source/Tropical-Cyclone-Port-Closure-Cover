;; Berth Downtime Payouts Contract
;; Calculates and executes parametric payouts based on port closures
;; Manages policies, premiums, coverage limits, and weighted berth capacity payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-policy-not-found (err u301))
(define-constant err-insufficient-coverage (err u302))
(define-constant err-invalid-premium (err u303))
(define-constant err-policy-expired (err u304))
(define-constant err-policy-not-active (err u305))
(define-constant err-claim-already-processed (err u306))
(define-constant err-insufficient-funds (err u307))
(define-constant err-invalid-downtime (err u308))
(define-constant err-unauthorized (err u309))

;; Payout calculation constants
(define-constant hours-per-day u24)
(define-constant min-downtime-hours u12)
(define-constant max-payout-days u90)
(define-constant capacity-weight-divisor u10000)

;; Data variables
(define-data-var total-policies uint u0)
(define-data-var total-claims uint u0)
(define-data-var total-payouts uint u0)
(define-data-var premium-pool uint u0)
(define-data-var contract-active bool true)

;; Data maps
(define-map policy-registry
  { policy-id: (string-ascii 32) }
  {
    policyholder: principal,
    port-id: (string-ascii 32),
    premium-paid: uint,
    coverage-limit: uint,
    per-day-payout: uint,
    start-date: uint,
    end-date: uint,
    is-active: bool
  }
)

(define-map policy-claims
  { policy-id: (string-ascii 32), claim-id: uint }
  {
    event-id: uint,
    cyclone-id: (string-ascii 32),
    downtime-hours: uint,
    berth-capacity-weight: uint,
    payout-amount: uint,
    claim-date: uint,
    processed: bool,
    approved: bool
  }
)

(define-map policy-balances
  { policy-id: (string-ascii 32) }
  {
    remaining-coverage: uint,
    total-claimed: uint,
    claim-count: uint
  }
)

(define-map berth-coverage
  { policy-id: (string-ascii 32), berth-id: (string-ascii 32) }
  {
    capacity-weight: uint,
    coverage-percentage: uint,
    insured-value: uint
  }
)

(define-map payout-history
  { policy-id: (string-ascii 32), payout-id: uint }
  {
    amount: uint,
    recipient: principal,
    timestamp: uint,
    claim-id: uint
  }
)

(define-map authorized-processors
  { processor: principal }
  {
    is-authorized: bool,
    processor-type: (string-ascii 32)
  }
)

;; Private functions
(define-private (calculate-payout 
    (downtime-hours uint)
    (per-day-rate uint)
    (capacity-weight uint))
  (let
    (
      (downtime-days (/ downtime-hours hours-per-day))
      (capped-days (if (> downtime-days max-payout-days) max-payout-days downtime-days))
      (base-payout (* capped-days per-day-rate))
      (weighted-payout (/ (* base-payout capacity-weight) capacity-weight-divisor))
    )
    weighted-payout
  )
)

(define-private (is-policy-valid (policy-id (string-ascii 32)))
  (match (map-get? policy-registry { policy-id: policy-id })
    policy-data
      (and
        (get is-active policy-data)
        (<= (get start-date policy-data) burn-block-height)
        (>= (get end-date policy-data) burn-block-height)
      )
    false
  )
)

(define-private (has-sufficient-coverage (policy-id (string-ascii 32)) (amount uint))
  (match (map-get? policy-balances { policy-id: policy-id })
    balance-data (>= (get remaining-coverage balance-data) amount)
    false
  )
)

(define-private (is-authorized-processor (processor principal))
  (match (map-get? authorized-processors { processor: processor })
    processor-data (get is-authorized processor-data)
    false
  )
)

;; Public functions
(define-public (authorize-processor (processor principal) (processor-type (string-ascii 32)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-processors
      { processor: processor }
      {
        is-authorized: true,
        processor-type: processor-type
      }
    ))
  )
)

(define-public (create-policy
    (policy-id (string-ascii 32))
    (policyholder principal)
    (port-id (string-ascii 32))
    (premium uint)
    (coverage-limit uint)
    (per-day-payout uint)
    (duration-blocks uint))
  (begin
    (asserts! (var-get contract-active) err-policy-not-active)
    (asserts! (> premium u0) err-invalid-premium)
    (asserts! (> coverage-limit u0) err-insufficient-coverage)
    
    (let
      (
        (end-block (+ burn-block-height duration-blocks))
      )
      
      ;; Create policy
      (map-set policy-registry
        { policy-id: policy-id }
        {
          policyholder: policyholder,
          port-id: port-id,
          premium-paid: premium,
          coverage-limit: coverage-limit,
          per-day-payout: per-day-payout,
          start-date: burn-block-height,
          end-date: end-block,
          is-active: true
        }
      )
      
      ;; Initialize policy balance
      (map-set policy-balances
        { policy-id: policy-id }
        {
          remaining-coverage: coverage-limit,
          total-claimed: u0,
          claim-count: u0
        }
      )
      
      ;; Add premium to pool
      (var-set premium-pool (+ (var-get premium-pool) premium))
      (var-set total-policies (+ (var-get total-policies) u1))
      
      (ok true)
    )
  )
)

(define-public (register-berth-coverage
    (policy-id (string-ascii 32))
    (berth-id (string-ascii 32))
    (capacity-weight uint)
    (coverage-percentage uint)
    (insured-value uint))
  (begin
    (asserts! (is-policy-valid policy-id) err-policy-not-found)
    
    (match (map-get? policy-registry { policy-id: policy-id })
      policy-data
        (begin
          (asserts! (is-eq (get policyholder policy-data) tx-sender) err-unauthorized)
          
          (map-set berth-coverage
            { policy-id: policy-id, berth-id: berth-id }
            {
              capacity-weight: capacity-weight,
              coverage-percentage: coverage-percentage,
              insured-value: insured-value
            }
          )
          
          (ok true)
        )
      err-policy-not-found
    )
  )
)

(define-public (file-claim
    (policy-id (string-ascii 32))
    (event-id uint)
    (cyclone-id (string-ascii 32))
    (downtime-hours uint)
    (berth-capacity-weight uint))
  (begin
    (asserts! (var-get contract-active) err-policy-not-active)
    (asserts! (is-policy-valid policy-id) err-policy-not-active)
    (asserts! (>= downtime-hours min-downtime-hours) err-invalid-downtime)
    
    (match (map-get? policy-registry { policy-id: policy-id })
      policy-data
        (let
          (
            (claim-id (var-get total-claims))
            (per-day-rate (get per-day-payout policy-data))
            (payout-amount (calculate-payout downtime-hours per-day-rate berth-capacity-weight))
          )
          
          (asserts! (has-sufficient-coverage policy-id payout-amount) err-insufficient-coverage)
          
          ;; Record claim
          (map-set policy-claims
            { policy-id: policy-id, claim-id: claim-id }
            {
              event-id: event-id,
              cyclone-id: cyclone-id,
              downtime-hours: downtime-hours,
              berth-capacity-weight: berth-capacity-weight,
              payout-amount: payout-amount,
              claim-date: burn-block-height,
              processed: false,
              approved: false
            }
          )
          
          (var-set total-claims (+ (var-get total-claims) u1))
          
          (ok claim-id)
        )
      err-policy-not-found
    )
  )
)

(define-public (process-claim
    (policy-id (string-ascii 32))
    (claim-id uint)
    (approve bool))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-authorized-processor tx-sender)) err-unauthorized)
    
    (match (map-get? policy-claims { policy-id: policy-id, claim-id: claim-id })
      claim-data
        (begin
          (asserts! (not (get processed claim-data)) err-claim-already-processed)
          
          (if approve
            (let
              (
                (payout-amount (get payout-amount claim-data))
              )
              
              ;; Update claim status
              (map-set policy-claims
                { policy-id: policy-id, claim-id: claim-id }
                (merge claim-data { processed: true, approved: true })
              )
              
              ;; Update policy balance
              (match (map-get? policy-balances { policy-id: policy-id })
                balance-data
                  (begin
                    (map-set policy-balances
                      { policy-id: policy-id }
                      {
                        remaining-coverage: (- (get remaining-coverage balance-data) payout-amount),
                        total-claimed: (+ (get total-claimed balance-data) payout-amount),
                        claim-count: (+ (get claim-count balance-data) u1)
                      }
                    )
                    
                    ;; Record payout
                    (match (map-get? policy-registry { policy-id: policy-id })
                      policy-data
                        (begin
                          (map-set payout-history
                            { policy-id: policy-id, payout-id: (var-get total-payouts) }
                            {
                              amount: payout-amount,
                              recipient: (get policyholder policy-data),
                              timestamp: burn-block-height,
                              claim-id: claim-id
                            }
                          )
                          
                          (var-set total-payouts (+ (var-get total-payouts) u1))
                          (ok payout-amount)
                        )
                      err-policy-not-found
                    )
                  )
                err-policy-not-found
              )
            )
            (begin
              ;; Deny claim
              (map-set policy-claims
                { policy-id: policy-id, claim-id: claim-id }
                (merge claim-data { processed: true, approved: false })
              )
              (ok u0)
            )
          )
        )
      err-policy-not-found
    )
  )
)

(define-public (cancel-policy (policy-id (string-ascii 32)))
  (begin
    (match (map-get? policy-registry { policy-id: policy-id })
      policy-data
        (begin
          (asserts! (or
            (is-eq tx-sender contract-owner)
            (is-eq tx-sender (get policyholder policy-data))) err-unauthorized)
          
          (map-set policy-registry
            { policy-id: policy-id }
            (merge policy-data { is-active: false })
          )
          
          (ok true)
        )
      err-policy-not-found
    )
  )
)

;; Read-only functions
(define-read-only (get-policy-info (policy-id (string-ascii 32)))
  (map-get? policy-registry { policy-id: policy-id })
)

(define-read-only (get-policy-balance (policy-id (string-ascii 32)))
  (map-get? policy-balances { policy-id: policy-id })
)

(define-read-only (get-claim-info (policy-id (string-ascii 32)) (claim-id uint))
  (map-get? policy-claims { policy-id: policy-id, claim-id: claim-id })
)

(define-read-only (get-berth-coverage-info (policy-id (string-ascii 32)) (berth-id (string-ascii 32)))
  (map-get? berth-coverage { policy-id: policy-id, berth-id: berth-id })
)

(define-read-only (get-payout-info (policy-id (string-ascii 32)) (payout-id uint))
  (map-get? payout-history { policy-id: policy-id, payout-id: payout-id })
)

(define-read-only (calculate-payout-estimate
    (downtime-hours uint)
    (per-day-rate uint)
    (capacity-weight uint))
  (ok (calculate-payout downtime-hours per-day-rate capacity-weight))
)

(define-read-only (is-policy-active (policy-id (string-ascii 32)))
  (is-policy-valid policy-id)
)

(define-read-only (get-contract-stats)
  {
    owner: contract-owner,
    total-policies: (var-get total-policies),
    total-claims: (var-get total-claims),
    total-payouts: (var-get total-payouts),
    premium-pool: (var-get premium-pool),
    active: (var-get contract-active)
  }
)

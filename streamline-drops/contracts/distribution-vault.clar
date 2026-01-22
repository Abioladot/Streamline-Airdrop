;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-claimed (err u103))
(define-constant err-invalid-proof (err u104))
(define-constant err-campaign-ended (err u105))
(define-constant err-campaign-not-started (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-campaign-active (err u108))

;; Data Variables
(define-data-var next-campaign-id uint u1)
(define-data-var total-campaigns uint u0)
(define-data-var total-distributed uint u0)

;; Campaign Structure
(define-map campaigns
  uint
  {
    creator: principal,
    name: (string-ascii 100),
    merkle-root: (buff 32),
    total-allocation: uint,
    claimed-amount: uint,
    start-height: uint,
    end-height: uint,
    is-active: bool,
    per-claim-amount: uint,
    total-recipients: uint
  }
)

;; Claim Records
(define-map claims
  { campaign-id: uint, recipient: principal }
  {
    amount: uint,
    claimed-at: uint,
    proof-hash: (buff 32)
  }
)

;; Campaign Statistics
(define-map campaign-stats
  uint
  {
    total-claims: uint,
    unique-claimants: uint,
    remaining-allocation: uint
  }
)

;; Recipient whitelist for each campaign
(define-map whitelisted-recipients
  { campaign-id: uint, recipient: principal }
  bool
)

;; Admin Functions
(define-public (create-campaign
    (name (string-ascii 100))
    (merkle-root (buff 32))
    (total-allocation uint)
    (start-height uint)
    (end-height uint)
    (per-claim-amount uint)
    (total-recipients uint))
  (let (
    (campaign-id (var-get next-campaign-id))
  )
    (asserts! (> total-allocation u0) err-insufficient-funds)
    (asserts! (> end-height start-height) err-unauthorized)
    (asserts! (> per-claim-amount u0) err-unauthorized)
    
    ;; Transfer tokens to contract
    (try! (stx-transfer? total-allocation tx-sender (as-contract tx-sender)))
    
    ;; Create campaign
    (map-set campaigns campaign-id {
      creator: tx-sender,
      name: name,
      merkle-root: merkle-root,
      total-allocation: total-allocation,
      claimed-amount: u0,
      start-height: start-height,
      end-height: end-height,
      is-active: true,
      per-claim-amount: per-claim-amount,
      total-recipients: total-recipients
    })
    
    ;; Initialize stats
    (map-set campaign-stats campaign-id {
      total-claims: u0,
      unique-claimants: u0,
      remaining-allocation: total-allocation
    })
    
    ;; Update counters
    (var-set next-campaign-id (+ campaign-id u1))
    (var-set total-campaigns (+ (var-get total-campaigns) u1))
    
    (ok campaign-id)))

(define-public (pause-campaign (campaign-id uint))
  (let (
    (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator campaign)) err-owner-only)
    (map-set campaigns campaign-id (merge campaign { is-active: false }))
    (ok true)))

(define-public (resume-campaign (campaign-id uint))
  (let (
    (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator campaign)) err-owner-only)
    (asserts! (< stacks-block-height (get end-height campaign)) err-campaign-ended)
    (map-set campaigns campaign-id (merge campaign { is-active: true }))
    (ok true)))

;; Core Claim Function
(define-public (claim-airdrop
    (campaign-id uint)
    (proof (buff 32)))
  (let (
    (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    (stats (unwrap! (map-get? campaign-stats campaign-id) err-not-found))
    (claim-key { campaign-id: campaign-id, recipient: tx-sender })
    (claim-amount (get per-claim-amount campaign))
  )
    ;; Validations
    (asserts! (get is-active campaign) err-campaign-active)
    (asserts! (>= stacks-block-height (get start-height campaign)) err-campaign-not-started)
    (asserts! (< stacks-block-height (get end-height campaign)) err-campaign-ended)
    (asserts! (is-none (map-get? claims claim-key)) err-already-claimed)
    (asserts! (>= (get remaining-allocation stats) claim-amount) err-insufficient-funds)
    
    ;; Verify merkle proof (simplified - in production use proper merkle verification)
    (asserts! (verify-merkle-proof proof (get merkle-root campaign) tx-sender) err-invalid-proof)
    
    ;; Record claim
    (map-set claims claim-key {
      amount: claim-amount,
      claimed-at: stacks-block-height,
      proof-hash: proof
    })
    
    ;; Update campaign
    (map-set campaigns campaign-id (merge campaign {
      claimed-amount: (+ (get claimed-amount campaign) claim-amount)
    }))
    
    ;; Update stats
    (map-set campaign-stats campaign-id (merge stats {
      total-claims: (+ (get total-claims stats) u1),
      unique-claimants: (+ (get unique-claimants stats) u1),
      remaining-allocation: (- (get remaining-allocation stats) claim-amount)
    }))
    
    ;; Update global counter
    (var-set total-distributed (+ (var-get total-distributed) claim-amount))
    
    ;; Transfer tokens
    (try! (as-contract (stx-transfer? claim-amount tx-sender tx-sender)))
    
    (ok claim-amount)))

;; Batch whitelist function
(define-public (whitelist-recipients (campaign-id uint) (recipients (list 100 principal)))
  (let (
    (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator campaign)) err-owner-only)
    (ok (fold add-recipient-to-whitelist recipients campaign-id))))

;; Fold helper for whitelisting recipients
(define-private (add-recipient-to-whitelist (recipient principal) (campaign-id uint))
  (begin
    (map-set whitelisted-recipients { campaign-id: campaign-id, recipient: recipient } true)
    campaign-id))

;; Withdraw unclaimed tokens after campaign ends
(define-public (withdraw-unclaimed (campaign-id uint))
  (let (
    (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    (stats (unwrap! (map-get? campaign-stats campaign-id) err-not-found))
    (unclaimed-amount (get remaining-allocation stats))
  )
    (asserts! (is-eq tx-sender (get creator campaign)) err-owner-only)
    (asserts! (>= stacks-block-height (get end-height campaign)) err-campaign-active)
    (asserts! (> unclaimed-amount u0) err-insufficient-funds)
    
    ;; Update stats to zero remaining
    (map-set campaign-stats campaign-id (merge stats { remaining-allocation: u0 }))
    
    ;; Transfer unclaimed tokens back to creator
    (try! (as-contract (stx-transfer? unclaimed-amount tx-sender (get creator campaign))))
    
    (ok unclaimed-amount)))

;; Simplified merkle proof verification (placeholder)
(define-private (verify-merkle-proof (proof (buff 32)) (root (buff 32)) (recipient principal))
  ;; In production: implement proper merkle tree verification
  ;; This is a simplified version for demonstration
  (is-eq (sha256 proof) root))

;; Read-Only Functions
(define-read-only (get-campaign (campaign-id uint))
  (ok (map-get? campaigns campaign-id)))

(define-read-only (get-campaign-stats (campaign-id uint))
  (ok (map-get? campaign-stats campaign-id)))

(define-read-only (get-claim-status (campaign-id uint) (recipient principal))
  (ok (map-get? claims { campaign-id: campaign-id, recipient: recipient })))

(define-read-only (is-whitelisted (campaign-id uint) (recipient principal))
  (ok (default-to false (map-get? whitelisted-recipients 
    { campaign-id: campaign-id, recipient: recipient }))))

(define-read-only (get-platform-stats)
  (ok {
    total-campaigns: (var-get total-campaigns),
    total-distributed: (var-get total-distributed),
    next-campaign-id: (var-get next-campaign-id)
  }))

(define-read-only (can-claim (campaign-id uint) (recipient principal))
  (match (map-get? campaigns campaign-id)
    campaign
      (ok {
        is-active: (get is-active campaign),
        has-started: (>= stacks-block-height (get start-height campaign)),
        not-ended: (< stacks-block-height (get end-height campaign)),
        not-claimed: (is-none (map-get? claims { campaign-id: campaign-id, recipient: recipient })),
        has-funds: (>= (get remaining-allocation 
          (unwrap-panic (map-get? campaign-stats campaign-id))) 
          (get per-claim-amount campaign))
      })
    (err err-not-found)))

(define-read-only (estimate-gas-cost)
  (ok u5000)) ;; Estimated STX for gas
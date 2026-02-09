;; Disaster Claims Insurance Contract
;; A comprehensive smart contract for managing disaster insurance policies and claims
;; with geospatial verification and witness attestation system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-policy (err u103))
(define-constant err-policy-expired (err u104))
(define-constant err-policy-inactive (err u105))
(define-constant err-claim-exists (err u106))
(define-constant err-claim-not-found (err u107))
(define-constant err-insufficient-witnesses (err u108))
(define-constant err-already-attested (err u109))
(define-constant err-insufficient-funds (err u110))
(define-constant err-payout-processed (err u111))
(define-constant err-invalid-coordinates (err u112))
(define-constant err-invalid-amount (err u113))
(define-constant err-claim-not-approved (err u114))
(define-constant err-not-witness (err u115))

(define-constant min-witness-threshold u3)

;; Data Variables
(define-data-var policy-id-nonce uint u0)
(define-data-var claim-id-nonce uint u0)
(define-data-var zone-id-nonce uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps

;; Policy structure storing all insurance policy details
(define-map policies
  { policy-id: uint }
  {
    holder: principal,
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    end-block: uint,
    status: (string-ascii 20),
    claimed: bool
  }
)

;; Claims structure with geospatial data and verification status
(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    latitude: int,
    longitude: int,
    damage-description: (string-utf8 500),
    estimated-loss: uint,
    submitted-at: uint,
    witness-count: uint,
    status: (string-ascii 20),
    payout-processed: bool
  }
)

;; Track witness attestations for each claim
(define-map witness-attestations
  { claim-id: uint, witness: principal }
  {
    attested: bool,
    attestation-block: uint,
    verification-notes: (string-utf8 200)
  }
)

;; Authorized witnesses who can verify claims
(define-map authorized-witnesses
  { witness: principal }
  {
    authorized: bool,
    added-at: uint,
    total-attestations: uint
  }
)

;; Disaster zones with geographic boundaries
(define-map disaster-zones
  { zone-id: uint }
  {
    name: (string-ascii 50),
    min-latitude: int,
    max-latitude: int,
    min-longitude: int,
    max-longitude: int,
    active: bool,
    created-at: uint
  }
)

;; Read-only functions

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-witness-attestation (claim-id uint) (witness principal))
  (map-get? witness-attestations { claim-id: claim-id, witness: witness })
)

(define-read-only (is-authorized-witness (witness principal))
  (match (map-get? authorized-witnesses { witness: witness })
    witness-data (get authorized witness-data)
    false
  )
)

(define-read-only (get-disaster-zone (zone-id uint))
  (map-get? disaster-zones { zone-id: zone-id })
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (get-policy-id-nonce)
  (var-get policy-id-nonce)
)

(define-read-only (get-claim-id-nonce)
  (var-get claim-id-nonce)
)

;; Validation functions

(define-private (is-policy-active (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy
      (and
        (is-eq (get status policy) "active")
        (>= stacks-block-height (get start-block policy))
        (<= stacks-block-height (get end-block policy))
        (not (get claimed policy))
      )
    false
  )
)

(define-private (validate-coordinates (latitude int) (longitude int))
  (and
    (>= latitude -90000000)
    (<= latitude 90000000)
    (>= longitude -180000000)
    (<= longitude 180000000)
  )
)

(define-private (check-claim-in-zone (claim-id uint) (zone-id uint))
  (match (map-get? claims { claim-id: claim-id })
    claim
      (match (map-get? disaster-zones { zone-id: zone-id })
        zone
          (and
            (get active zone)
            (>= (get latitude claim) (get min-latitude zone))
            (<= (get latitude claim) (get max-latitude zone))
            (>= (get longitude claim) (get min-longitude zone))
            (<= (get longitude claim) (get max-longitude zone))
          )
        false
      )
    false
  )
)

;; Public functions

;; Purchase a new insurance policy
(define-public (purchase-policy (coverage-amount uint) (premium-amount uint) (duration-blocks uint))
  (let
    (
      (new-policy-id (+ (var-get policy-id-nonce) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (> coverage-amount u0) err-invalid-amount)
    (asserts! (> premium-amount u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
    
    (map-set policies
      { policy-id: new-policy-id }
      {
        holder: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium-amount,
        start-block: start-block,
        end-block: end-block,
        status: "active",
        claimed: false
      }
    )
    
    (var-set policy-id-nonce new-policy-id)
    (var-set contract-balance (+ (var-get contract-balance) premium-amount))
    (ok new-policy-id)
  )
)

;; Submit a claim with geospatial data
(define-public (submit-claim 
  (policy-id uint) 
  (latitude int) 
  (longitude int) 
  (damage-description (string-utf8 500)) 
  (estimated-loss uint)
)
  (let
    (
      (new-claim-id (+ (var-get claim-id-nonce) u1))
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
    )
    (asserts! (is-eq (get holder policy) tx-sender) err-unauthorized)
    (asserts! (is-policy-active policy-id) err-policy-inactive)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (> estimated-loss u0) err-invalid-amount)
    (asserts! (<= estimated-loss (get coverage-amount policy)) err-invalid-amount)
    
    (map-set claims
      { claim-id: new-claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        latitude: latitude,
        longitude: longitude,
        damage-description: damage-description,
        estimated-loss: estimated-loss,
        submitted-at: stacks-block-height,
        witness-count: u0,
        status: "pending",
        payout-processed: false
      }
    )
    
    (var-set claim-id-nonce new-claim-id)
    (ok new-claim-id)
  )
)

;; Add witness attestation to a claim
(define-public (add-witness-attestation 
  (claim-id uint) 
  (verification-notes (string-utf8 200))
)
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-claim-not-found))
      (witness-data (unwrap! (map-get? authorized-witnesses { witness: tx-sender }) err-not-witness))
      (existing-attestation (map-get? witness-attestations { claim-id: claim-id, witness: tx-sender }))
    )
    (asserts! (get authorized witness-data) err-not-witness)
    (asserts! (is-none existing-attestation) err-already-attested)
    (asserts! (is-eq (get status claim) "pending") err-claim-not-approved)
    
    (map-set witness-attestations
      { claim-id: claim-id, witness: tx-sender }
      {
        attested: true,
        attestation-block: stacks-block-height,
        verification-notes: verification-notes
      }
    )
    
    (let
      (
        (new-witness-count (+ (get witness-count claim) u1))
      )
      (map-set claims
        { claim-id: claim-id }
        (merge claim { witness-count: new-witness-count })
      )
      
      (map-set authorized-witnesses
        { witness: tx-sender }
        (merge witness-data { total-attestations: (+ (get total-attestations witness-data) u1) })
      )
      
      (if (>= new-witness-count min-witness-threshold)
        (begin
          (map-set claims
            { claim-id: claim-id }
            (merge claim { witness-count: new-witness-count, status: "approved" })
          )
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Process payout for approved claim
(define-public (process-payout (claim-id uint))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-claim-not-found))
      (policy (unwrap! (map-get? policies { policy-id: (get policy-id claim) }) err-not-found))
      (payout-amount (get estimated-loss claim))
    )
    (asserts! (is-eq (get claimant claim) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status claim) "approved") err-claim-not-approved)
    (asserts! (not (get payout-processed claim)) err-payout-processed)
    (asserts! (>= (get witness-count claim) min-witness-threshold) err-insufficient-witnesses)
    (asserts! (>= (var-get contract-balance) payout-amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim))))
    
    (map-set claims
      { claim-id: claim-id }
      (merge claim { payout-processed: true, status: "paid" })
    )
    
    (map-set policies
      { policy-id: (get policy-id claim) }
      (merge policy { claimed: true, status: "claimed" })
    )
    
    (var-set contract-balance (- (var-get contract-balance) payout-amount))
    (ok payout-amount)
  )
)

;; Admin function to authorize witnesses
(define-public (authorize-witness (witness principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-witnesses
      { witness: witness }
      {
        authorized: true,
        added-at: stacks-block-height,
        total-attestations: u0
      }
    )
    (ok true)
  )
)

;; Admin function to revoke witness authorization
(define-public (revoke-witness (witness principal))
  (let
    (
      (witness-data (unwrap! (map-get? authorized-witnesses { witness: witness }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-witnesses
      { witness: witness }
      (merge witness-data { authorized: false })
    )
    (ok true)
  )
)

;; Add a disaster zone with geographic boundaries
(define-public (add-disaster-zone 
  (name (string-ascii 50))
  (min-lat int)
  (max-lat int)
  (min-lon int)
  (max-lon int)
)
  (let
    (
      (new-zone-id (+ (var-get zone-id-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (validate-coordinates min-lat min-lon) err-invalid-coordinates)
    (asserts! (validate-coordinates max-lat max-lon) err-invalid-coordinates)
    (asserts! (< min-lat max-lat) err-invalid-coordinates)
    (asserts! (< min-lon max-lon) err-invalid-coordinates)
    
    (map-set disaster-zones
      { zone-id: new-zone-id }
      {
        name: name,
        min-latitude: min-lat,
        max-latitude: max-lat,
        min-longitude: min-lon,
        max-longitude: max-lon,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set zone-id-nonce new-zone-id)
    (ok new-zone-id)
  )
)

;; Deactivate a disaster zone
(define-public (deactivate-zone (zone-id uint))
  (let
    (
      (zone (unwrap! (map-get? disaster-zones { zone-id: zone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set disaster-zones
      { zone-id: zone-id }
      (merge zone { active: false })
    )
    (ok true)
  )
)

;; Fund the contract with additional balance
(define-public (fund-contract (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; Emergency withdrawal for contract owner
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get contract-balance)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    (ok true)
  )
)

;; Get policy holder address
(define-read-only (get-policy-holder (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (some (get holder policy))
    none
  )
)

;; Check if claim meets witness threshold
(define-read-only (is-claim-approved (claim-id uint))
  (match (map-get? claims { claim-id: claim-id })
    claim (>= (get witness-count claim) min-witness-threshold)
    false
  )
)

;; Get total attestations by a witness
(define-read-only (get-witness-stats (witness principal))
  (map-get? authorized-witnesses { witness: witness })
)

;; title: disaster-claims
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


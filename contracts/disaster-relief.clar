;; Disaster Relief Aid Distribution Smart Contract
;; Transparent donation distribution with GPS-verified delivery tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-campaign-closed (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-invalid-status (err u107))
(define-constant err-invalid-gps (err u108))
(define-constant err-already-delivered (err u109))
(define-constant err-not-authorized-distributor (err u110))

;; Data Variables
(define-data-var campaign-nonce uint u0)
(define-data-var beneficiary-nonce uint u0)
(define-data-var distribution-nonce uint u0)

;; Data Maps

;; Campaign tracking
(define-map campaigns
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    organizer: principal,
    target-amount: uint,
    raised-amount: uint,
    is-active: bool,
    created-at: uint,
    disaster-type: (string-ascii 50),
    location: (string-ascii 100)
  }
)

;; Donation tracking
(define-map donations
  { campaign-id: uint, donor: principal }
  {
    amount: uint,
    timestamp: uint
  }
)

;; Beneficiary registration
(define-map beneficiaries
  uint
  {
    campaign-id: uint,
    wallet: principal,
    name: (string-ascii 100),
    location: (string-ascii 100),
    gps-latitude: int,
    gps-longitude: int,
    needs-description: (string-ascii 300),
    allocated-amount: uint,
    received-amount: uint,
    verified: bool,
    registered-at: uint
  }
)

;; Distribution tracking with GPS verification
(define-map distributions
  uint
  {
    beneficiary-id: uint,
    campaign-id: uint,
    distributor: principal,
    amount: uint,
    delivery-gps-latitude: int,
    delivery-gps-longitude: int,
    delivery-timestamp: uint,
    proof-hash: (buff 32),
    status: (string-ascii 20)
  }
)

;; Authorized distributors per campaign
(define-map authorized-distributors
  { campaign-id: uint, distributor: principal }
  bool
)

;; Campaign donor list
(define-map campaign-donor-count
  uint
  uint
)

;; Beneficiary distribution history
(define-map beneficiary-distributions
  uint
  (list 20 uint)
)

;; Read-only functions

(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns campaign-id)
)

(define-read-only (get-beneficiary (beneficiary-id uint))
  (map-get? beneficiaries beneficiary-id)
)

(define-read-only (get-distribution (distribution-id uint))
  (map-get? distributions distribution-id)
)

(define-read-only (get-donation (campaign-id uint) (donor principal))
  (map-get? donations { campaign-id: campaign-id, donor: donor })
)

(define-read-only (is-authorized-distributor (campaign-id uint) (distributor principal))
  (default-to false (map-get? authorized-distributors { campaign-id: campaign-id, distributor: distributor }))
)

(define-read-only (get-campaign-stats (campaign-id uint))
  (match (get-campaign campaign-id)
    campaign (ok {
      raised: (get raised-amount campaign),
      target: (get target-amount campaign),
      is-active: (get is-active campaign),
      donor-count: (default-to u0 (map-get? campaign-donor-count campaign-id))
    })
    err-not-found
  )
)

(define-read-only (get-beneficiary-details (beneficiary-id uint))
  (match (get-beneficiary beneficiary-id)
    beneficiary (ok {
      wallet: (get wallet beneficiary),
      allocated: (get allocated-amount beneficiary),
      received: (get received-amount beneficiary),
      verified: (get verified beneficiary),
      location: (get location beneficiary)
    })
    err-not-found
  )
)

(define-read-only (calculate-gps-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  (let
    (
      (lat-diff (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
      (lon-diff (if (> lon1 lon2) (- lon1 lon2) (- lon2 lon1)))
    )
    (+ lat-diff lon-diff)
  )
)

;; Public functions

(define-public (create-campaign 
    (name (string-ascii 100))
    (description (string-ascii 500))
    (target-amount uint)
    (disaster-type (string-ascii 50))
    (location (string-ascii 100))
  )
  (let
    (
      (campaign-id (var-get campaign-nonce))
    )
    (asserts! (> target-amount u0) err-invalid-amount)
    (map-set campaigns campaign-id {
      name: name,
      description: description,
      organizer: tx-sender,
      target-amount: target-amount,
      raised-amount: u0,
      is-active: true,
      created-at: stacks-block-height,
      disaster-type: disaster-type,
      location: location
    })
    (var-set campaign-nonce (+ campaign-id u1))
    (ok campaign-id)
  )
)

(define-public (donate (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (current-raised (get raised-amount campaign))
      (existing-donation (map-get? donations { campaign-id: campaign-id, donor: tx-sender }))
    )
    (asserts! (get is-active campaign) err-campaign-closed)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update donation record
    (match existing-donation
      prev-donation
      (map-set donations
        { campaign-id: campaign-id, donor: tx-sender }
        {
          amount: (+ (get amount prev-donation) amount),
          timestamp: stacks-block-height
        }
      )
      (begin
        (map-set donations
          { campaign-id: campaign-id, donor: tx-sender }
          { amount: amount, timestamp: stacks-block-height }
        )
        (map-set campaign-donor-count campaign-id 
          (+ (default-to u0 (map-get? campaign-donor-count campaign-id)) u1)
        )
      )
    )
    
    ;; Update campaign raised amount
    (map-set campaigns campaign-id
      (merge campaign { raised-amount: (+ current-raised amount) })
    )
    
    (ok true)
  )
)

(define-public (register-beneficiary
    (campaign-id uint)
    (name (string-ascii 100))
    (location (string-ascii 100))
    (gps-latitude int)
    (gps-longitude int)
    (needs-description (string-ascii 300))
    (allocated-amount uint)
  )
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (beneficiary-id (var-get beneficiary-nonce))
    )
    (asserts! (is-eq tx-sender (get organizer campaign)) err-unauthorized)
    (asserts! (get is-active campaign) err-campaign-closed)
    (asserts! (> allocated-amount u0) err-invalid-amount)
    (asserts! (<= allocated-amount (get raised-amount campaign)) err-insufficient-funds)
    
    (map-set beneficiaries beneficiary-id {
      campaign-id: campaign-id,
      wallet: tx-sender,
      name: name,
      location: location,
      gps-latitude: gps-latitude,
      gps-longitude: gps-longitude,
      needs-description: needs-description,
      allocated-amount: allocated-amount,
      received-amount: u0,
      verified: false,
      registered-at: stacks-block-height
    })
    
    (var-set beneficiary-nonce (+ beneficiary-id u1))
    (ok beneficiary-id)
  )
)

(define-public (authorize-distributor (campaign-id uint) (distributor principal))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer campaign)) err-unauthorized)
    (map-set authorized-distributors
      { campaign-id: campaign-id, distributor: distributor }
      true
    )
    (ok true)
  )
)

(define-public (distribute-aid
    (beneficiary-id uint)
    (amount uint)
    (delivery-gps-latitude int)
    (delivery-gps-longitude int)
    (proof-hash (buff 32))
  )
  (let
    (
      (beneficiary (unwrap! (get-beneficiary beneficiary-id) err-not-found))
      (campaign-id (get campaign-id beneficiary))
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (distribution-id (var-get distribution-nonce))
      (gps-distance (calculate-gps-distance
        (get gps-latitude beneficiary)
        (get gps-longitude beneficiary)
        delivery-gps-latitude
        delivery-gps-longitude
      ))
    )
    (asserts! (is-authorized-distributor campaign-id tx-sender) err-not-authorized-distributor)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get allocated-amount beneficiary)) err-invalid-amount)
    (asserts! (<= (+ (get received-amount beneficiary) amount) (get allocated-amount beneficiary)) err-invalid-amount)
    (asserts! (<= gps-distance 1000000) err-invalid-gps)
    
    ;; Transfer STX from contract to beneficiary
    (try! (as-contract (stx-transfer? amount tx-sender (get wallet beneficiary))))
    
    ;; Record distribution
    (map-set distributions distribution-id {
      beneficiary-id: beneficiary-id,
      campaign-id: campaign-id,
      distributor: tx-sender,
      amount: amount,
      delivery-gps-latitude: delivery-gps-latitude,
      delivery-gps-longitude: delivery-gps-longitude,
      delivery-timestamp: stacks-block-height,
      proof-hash: proof-hash,
      status: "delivered"
    })
    
    ;; Update beneficiary received amount
    (map-set beneficiaries beneficiary-id
      (merge beneficiary {
        received-amount: (+ (get received-amount beneficiary) amount),
        verified: true
      })
    )
    
    ;; Update distribution history
    (let
      (
        (current-history (default-to (list) (map-get? beneficiary-distributions beneficiary-id)))
      )
      (map-set beneficiary-distributions beneficiary-id
        (unwrap-panic (as-max-len? (append current-history distribution-id) u20))
      )
    )
    
    (var-set distribution-nonce (+ distribution-id u1))
    (ok distribution-id)
  )
)

(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer campaign)) err-unauthorized)
    (asserts! (get is-active campaign) err-invalid-status)
    
    (map-set campaigns campaign-id
      (merge campaign { is-active: false })
    )
    (ok true)
  )
)

(define-public (update-beneficiary-verification (beneficiary-id uint) (verified bool))
  (let
    (
      (beneficiary (unwrap! (get-beneficiary beneficiary-id) err-not-found))
      (campaign (unwrap! (get-campaign (get campaign-id beneficiary)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer campaign)) err-unauthorized)
    
    (map-set beneficiaries beneficiary-id
      (merge beneficiary { verified: verified })
    )
    (ok true)
  )
)

(define-public (withdraw-unused-funds (campaign-id uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer campaign)) err-unauthorized)
    (asserts! (not (get is-active campaign)) err-invalid-status)
    
    (let
      (
        (balance (stx-get-balance (as-contract tx-sender)))
      )
      (asserts! (> balance u0) err-insufficient-funds)
      (try! (as-contract (stx-transfer? balance tx-sender (get organizer campaign))))
      (ok balance)
    )
  )
)

;; title: disaster-relief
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


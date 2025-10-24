;; Farm Production and Processing Coordinator
;; Manages farm production planning, harvest scheduling, and value-added processing coordination

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-quantity (err u105))
(define-constant err-invalid-date (err u106))

;; Data Variables
(define-data-var production-id-nonce uint u0)
(define-data-var harvest-id-nonce uint u0)
(define-data-var processing-id-nonce uint u0)
(define-data-var distribution-id-nonce uint u0)

;; Production Planning
(define-map production-plans
    uint
    {
        crop-name: (string-ascii 50),
        farm-address: principal,
        planting-date: uint,
        expected-harvest-date: uint,
        estimated-quantity: uint,
        actual-quantity: uint,
        status: (string-ascii 20),
        season: (string-ascii 20)
    }
)

;; Harvest Schedule
(define-map harvest-schedules
    uint
    {
        production-id: uint,
        harvest-date: uint,
        quantity-harvested: uint,
        quality-grade: (string-ascii 10),
        storage-location: (string-ascii 100),
        handler: principal
    }
)

;; Processing Coordination
(define-map processing-batches
    uint
    {
        harvest-id: uint,
        product-type: (string-ascii 50),
        processing-date: uint,
        processor-address: principal,
        input-quantity: uint,
        output-quantity: uint,
        status: (string-ascii 20),
        food-safety-cert: (string-ascii 100)
    }
)

;; Distribution Management
(define-map distributions
    uint
    {
        processing-id: uint,
        member-address: principal,
        quantity: uint,
        distribution-date: uint,
        status: (string-ascii 20),
        delivery-method: (string-ascii 50)
    }
)

;; Storage Facilities
(define-map storage-facilities
    (string-ascii 100)
    {
        capacity: uint,
        current-inventory: uint,
        facility-type: (string-ascii 50),
        temperature-controlled: bool,
        manager: principal
    }
)

;; Food Safety Compliance
(define-map safety-records
    uint
    {
        entity-id: uint,
        entity-type: (string-ascii 20),
        certification: (string-ascii 100),
        inspection-date: uint,
        expiry-date: uint,
        status: (string-ascii 20)
    }
)

;; Authorization Management
(define-map farm-managers principal bool)
(define-map processor-registry principal bool)

;; Read-Only Functions

(define-read-only (get-production-plan (production-id uint))
    (map-get? production-plans production-id)
)

(define-read-only (get-harvest-schedule (harvest-id uint))
    (map-get? harvest-schedules harvest-id)
)

(define-read-only (get-processing-batch (processing-id uint))
    (map-get? processing-batches processing-id)
)

(define-read-only (get-distribution (distribution-id uint))
    (map-get? distributions distribution-id)
)

(define-read-only (get-storage-facility (location (string-ascii 100)))
    (map-get? storage-facilities location)
)

(define-read-only (get-safety-record (record-id uint))
    (map-get? safety-records record-id)
)

(define-read-only (is-farm-manager (address principal))
    (default-to false (map-get? farm-managers address))
)

(define-read-only (is-registered-processor (address principal))
    (default-to false (map-get? processor-registry address))
)

(define-read-only (get-production-nonce)
    (ok (var-get production-id-nonce))
)

;; Public Functions

;; Authorization Management
(define-public (add-farm-manager (manager principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set farm-managers manager true))
    )
)

(define-public (register-processor (processor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set processor-registry processor true))
    )
)

;; Production Planning
(define-public (create-production-plan 
    (crop-name (string-ascii 50))
    (planting-date uint)
    (expected-harvest-date uint)
    (estimated-quantity uint)
    (season (string-ascii 20)))
    (let
        ((new-id (+ (var-get production-id-nonce) u1)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-farm-manager tx-sender)) err-unauthorized)
        (asserts! (> expected-harvest-date planting-date) err-invalid-date)
        (map-set production-plans new-id {
            crop-name: crop-name,
            farm-address: tx-sender,
            planting-date: planting-date,
            expected-harvest-date: expected-harvest-date,
            estimated-quantity: estimated-quantity,
            actual-quantity: u0,
            status: "planned",
            season: season
        })
        (var-set production-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (update-production-status (production-id uint) (new-status (string-ascii 20)))
    (let
        ((production (unwrap! (map-get? production-plans production-id) err-not-found)))
        (asserts! (or (is-eq tx-sender contract-owner) 
                     (is-eq tx-sender (get farm-address production))) err-unauthorized)
        (ok (map-set production-plans production-id 
            (merge production {status: new-status})))
    )
)

;; Harvest Scheduling
(define-public (schedule-harvest
    (production-id uint)
    (harvest-date uint)
    (quantity-harvested uint)
    (quality-grade (string-ascii 10))
    (storage-location (string-ascii 100)))
    (let
        ((new-id (+ (var-get harvest-id-nonce) u1))
         (production (unwrap! (map-get? production-plans production-id) err-not-found)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-farm-manager tx-sender)) err-unauthorized)
        (map-set harvest-schedules new-id {
            production-id: production-id,
            harvest-date: harvest-date,
            quantity-harvested: quantity-harvested,
            quality-grade: quality-grade,
            storage-location: storage-location,
            handler: tx-sender
        })
        (map-set production-plans production-id
            (merge production {actual-quantity: quantity-harvested}))
        (var-set harvest-id-nonce new-id)
        (ok new-id)
    )
)

;; Processing Coordination
(define-public (create-processing-batch
    (harvest-id uint)
    (product-type (string-ascii 50))
    (processing-date uint)
    (input-quantity uint)
    (food-safety-cert (string-ascii 100)))
    (let
        ((new-id (+ (var-get processing-id-nonce) u1))
         (harvest (unwrap! (map-get? harvest-schedules harvest-id) err-not-found)))
        (asserts! (is-registered-processor tx-sender) err-unauthorized)
        (asserts! (<= input-quantity (get quantity-harvested harvest)) err-insufficient-quantity)
        (map-set processing-batches new-id {
            harvest-id: harvest-id,
            product-type: product-type,
            processing-date: processing-date,
            processor-address: tx-sender,
            input-quantity: input-quantity,
            output-quantity: u0,
            status: "processing",
            food-safety-cert: food-safety-cert
        })
        (var-set processing-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (complete-processing (processing-id uint) (output-quantity uint))
    (let
        ((batch (unwrap! (map-get? processing-batches processing-id) err-not-found)))
        (asserts! (is-eq tx-sender (get processor-address batch)) err-unauthorized)
        (ok (map-set processing-batches processing-id
            (merge batch {
                output-quantity: output-quantity,
                status: "completed"
            })))
    )
)

;; Distribution Management
(define-public (create-distribution
    (processing-id uint)
    (member-address principal)
    (quantity uint)
    (distribution-date uint)
    (delivery-method (string-ascii 50)))
    (let
        ((new-id (+ (var-get distribution-id-nonce) u1))
         (batch (unwrap! (map-get? processing-batches processing-id) err-not-found)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-farm-manager tx-sender)) err-unauthorized)
        (asserts! (<= quantity (get output-quantity batch)) err-insufficient-quantity)
        (map-set distributions new-id {
            processing-id: processing-id,
            member-address: member-address,
            quantity: quantity,
            distribution-date: distribution-date,
            status: "scheduled",
            delivery-method: delivery-method
        })
        (var-set distribution-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (update-distribution-status (distribution-id uint) (new-status (string-ascii 20)))
    (let
        ((distribution (unwrap! (map-get? distributions distribution-id) err-not-found)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-farm-manager tx-sender)) err-unauthorized)
        (ok (map-set distributions distribution-id
            (merge distribution {status: new-status})))
    )
)

;; Storage Management
(define-public (register-storage-facility
    (location (string-ascii 100))
    (capacity uint)
    (facility-type (string-ascii 50))
    (temperature-controlled bool))
    (begin
        (asserts! (or (is-eq tx-sender contract-owner) (is-farm-manager tx-sender)) err-unauthorized)
        (asserts! (is-none (map-get? storage-facilities location)) err-already-exists)
        (ok (map-set storage-facilities location {
            capacity: capacity,
            current-inventory: u0,
            facility-type: facility-type,
            temperature-controlled: temperature-controlled,
            manager: tx-sender
        }))
    )
)

(define-public (update-storage-inventory 
    (location (string-ascii 100))
    (new-inventory uint))
    (let
        ((facility (unwrap! (map-get? storage-facilities location) err-not-found)))
        (asserts! (is-eq tx-sender (get manager facility)) err-unauthorized)
        (asserts! (<= new-inventory (get capacity facility)) err-insufficient-quantity)
        (ok (map-set storage-facilities location
            (merge facility {current-inventory: new-inventory})))
    )
)

;; Food Safety Compliance
(define-public (record-safety-compliance
    (entity-id uint)
    (entity-type (string-ascii 20))
    (certification (string-ascii 100))
    (inspection-date uint)
    (expiry-date uint))
    (begin
        (asserts! (or (is-eq tx-sender contract-owner) 
                     (is-farm-manager tx-sender)
                     (is-registered-processor tx-sender)) err-unauthorized)
        (asserts! (> expiry-date inspection-date) err-invalid-date)
        (ok (map-set safety-records entity-id {
            entity-id: entity-id,
            entity-type: entity-type,
            certification: certification,
            inspection-date: inspection-date,
            expiry-date: expiry-date,
            status: "active"
        }))
    )
)


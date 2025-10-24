;; Member Education and Engagement System
;; Coordinates educational programs, farm visits, and skill-sharing workshops with member participation tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-registered (err u203))
(define-constant err-capacity-exceeded (err u204))
(define-constant err-invalid-date (err u205))
(define-constant err-already-attended (err u206))

;; Data Variables
(define-data-var workshop-id-nonce uint u0)
(define-data-var farm-visit-id-nonce uint u0)
(define-data-var recipe-id-nonce uint u0)
(define-data-var feedback-id-nonce uint u0)

;; Workshop Management
(define-map workshops
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        workshop-type: (string-ascii 50),
        instructor: principal,
        date: uint,
        duration: uint,
        capacity: uint,
        enrolled-count: uint,
        location: (string-ascii 100),
        status: (string-ascii 20)
    }
)

;; Workshop Enrollment
(define-map workshop-enrollments
    {workshop-id: uint, member: principal}
    {
        enrolled-date: uint,
        attended: bool,
        completion-status: (string-ascii 20)
    }
)

;; Farm Visits
(define-map farm-visits
    uint
    {
        farm-name: (string-ascii 100),
        farm-address: principal,
        visit-date: uint,
        visit-type: (string-ascii 50),
        capacity: uint,
        registered-count: uint,
        activities: (string-ascii 200),
        status: (string-ascii 20)
    }
)

;; Farm Visit Registrations
(define-map visit-registrations
    {visit-id: uint, member: principal}
    {
        registration-date: uint,
        attended: bool,
        feedback-submitted: bool
    }
)

;; Member Participation Tracking
(define-map member-stats
    principal
    {
        workshops-attended: uint,
        farm-visits-attended: uint,
        total-participation-hours: uint,
        member-since: uint,
        active-status: bool
    }
)

;; Recipe Database
(define-map recipes
    uint
    {
        title: (string-ascii 100),
        contributor: principal,
        ingredients: (string-ascii 500),
        instructions: (string-ascii 1000),
        season: (string-ascii 20),
        category: (string-ascii 50),
        prep-time: uint,
        rating-sum: uint,
        rating-count: uint
    }
)

;; Expert Coordination
(define-map expert-registry
    principal
    {
        name: (string-ascii 100),
        expertise: (string-ascii 200),
        availability: bool,
        workshops-conducted: uint,
        rating: uint
    }
)

;; Feedback Collection
(define-map feedback-records
    uint
    {
        event-id: uint,
        event-type: (string-ascii 20),
        member: principal,
        rating: uint,
        comments: (string-ascii 500),
        submission-date: uint
    }
)

;; Resource Sharing
(define-map educational-resources
    uint
    {
        title: (string-ascii 100),
        resource-type: (string-ascii 50),
        content-url: (string-ascii 200),
        category: (string-ascii 50),
        uploader: principal,
        upload-date: uint,
        access-count: uint
    }
)

;; Read-Only Functions

(define-read-only (get-workshop (workshop-id uint))
    (map-get? workshops workshop-id)
)

(define-read-only (get-workshop-enrollment (workshop-id uint) (member principal))
    (map-get? workshop-enrollments {workshop-id: workshop-id, member: member})
)

(define-read-only (get-farm-visit (visit-id uint))
    (map-get? farm-visits visit-id)
)

(define-read-only (get-visit-registration (visit-id uint) (member principal))
    (map-get? visit-registrations {visit-id: visit-id, member: member})
)

(define-read-only (get-member-stats (member principal))
    (map-get? member-stats member)
)

(define-read-only (get-recipe (recipe-id uint))
    (map-get? recipes recipe-id)
)

(define-read-only (get-expert (expert principal))
    (map-get? expert-registry expert)
)

(define-read-only (get-feedback (feedback-id uint))
    (map-get? feedback-records feedback-id)
)

(define-read-only (get-resource (resource-id uint))
    (map-get? educational-resources resource-id)
)

(define-read-only (get-workshop-nonce)
    (ok (var-get workshop-id-nonce))
)

;; Public Functions

;; Expert Management
(define-public (register-expert
    (expert principal)
    (name (string-ascii 100))
    (expertise (string-ascii 200)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? expert-registry expert)) err-already-registered)
        (ok (map-set expert-registry expert {
            name: name,
            expertise: expertise,
            availability: true,
            workshops-conducted: u0,
            rating: u0
        }))
    )
)

(define-public (update-expert-availability (available bool))
    (let
        ((expert-info (unwrap! (map-get? expert-registry tx-sender) err-not-found)))
        (ok (map-set expert-registry tx-sender
            (merge expert-info {availability: available})))
    )
)

;; Workshop Management
(define-public (create-workshop
    (title (string-ascii 100))
    (description (string-ascii 500))
    (workshop-type (string-ascii 50))
    (date uint)
    (duration uint)
    (capacity uint)
    (location (string-ascii 100)))
    (let
        ((new-id (+ (var-get workshop-id-nonce) u1))
         (expert (unwrap! (map-get? expert-registry tx-sender) err-unauthorized)))
        (asserts! (get availability expert) err-unauthorized)
        (map-set workshops new-id {
            title: title,
            description: description,
            workshop-type: workshop-type,
            instructor: tx-sender,
            date: date,
            duration: duration,
            capacity: capacity,
            enrolled-count: u0,
            location: location,
            status: "scheduled"
        })
        (var-set workshop-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (enroll-in-workshop (workshop-id uint))
    (let
        ((workshop (unwrap! (map-get? workshops workshop-id) err-not-found))
         (current-enrollment (map-get? workshop-enrollments {workshop-id: workshop-id, member: tx-sender})))
        (asserts! (is-none current-enrollment) err-already-registered)
        (asserts! (< (get enrolled-count workshop) (get capacity workshop)) err-capacity-exceeded)
        (map-set workshop-enrollments {workshop-id: workshop-id, member: tx-sender} {
            enrolled-date: stacks-block-height,
            attended: false,
            completion-status: "enrolled"
        })
        (map-set workshops workshop-id
            (merge workshop {enrolled-count: (+ (get enrolled-count workshop) u1)}))
        (ok true)
    )
)

(define-public (mark-workshop-attendance (workshop-id uint) (member principal))
    (let
        ((workshop (unwrap! (map-get? workshops workshop-id) err-not-found))
         (enrollment (unwrap! (map-get? workshop-enrollments {workshop-id: workshop-id, member: member}) err-not-found))
         (member-info (default-to
            {workshops-attended: u0, farm-visits-attended: u0, total-participation-hours: u0, member-since: stacks-block-height, active-status: true}
            (map-get? member-stats member))))
        (asserts! (is-eq tx-sender (get instructor workshop)) err-unauthorized)
        (asserts! (not (get attended enrollment)) err-already-attended)
        (map-set workshop-enrollments {workshop-id: workshop-id, member: member}
            (merge enrollment {attended: true, completion-status: "completed"}))
        (map-set member-stats member
            (merge member-info {
                workshops-attended: (+ (get workshops-attended member-info) u1),
                total-participation-hours: (+ (get total-participation-hours member-info) (get duration workshop))
            }))
        (ok true)
    )
)

;; Farm Visit Management
(define-public (schedule-farm-visit
    (farm-name (string-ascii 100))
    (visit-date uint)
    (visit-type (string-ascii 50))
    (capacity uint)
    (activities (string-ascii 200)))
    (let
        ((new-id (+ (var-get farm-visit-id-nonce) u1)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-some (map-get? expert-registry tx-sender))) err-unauthorized)
        (map-set farm-visits new-id {
            farm-name: farm-name,
            farm-address: tx-sender,
            visit-date: visit-date,
            visit-type: visit-type,
            capacity: capacity,
            registered-count: u0,
            activities: activities,
            status: "scheduled"
        })
        (var-set farm-visit-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (register-for-farm-visit (visit-id uint))
    (let
        ((visit (unwrap! (map-get? farm-visits visit-id) err-not-found))
         (current-registration (map-get? visit-registrations {visit-id: visit-id, member: tx-sender})))
        (asserts! (is-none current-registration) err-already-registered)
        (asserts! (< (get registered-count visit) (get capacity visit)) err-capacity-exceeded)
        (map-set visit-registrations {visit-id: visit-id, member: tx-sender} {
            registration-date: stacks-block-height,
            attended: false,
            feedback-submitted: false
        })
        (map-set farm-visits visit-id
            (merge visit {registered-count: (+ (get registered-count visit) u1)}))
        (ok true)
    )
)

(define-public (mark-visit-attendance (visit-id uint) (member principal))
    (let
        ((visit (unwrap! (map-get? farm-visits visit-id) err-not-found))
         (registration (unwrap! (map-get? visit-registrations {visit-id: visit-id, member: member}) err-not-found))
         (member-info (default-to
            {workshops-attended: u0, farm-visits-attended: u0, total-participation-hours: u0, member-since: stacks-block-height, active-status: true}
            (map-get? member-stats member))))
        (asserts! (is-eq tx-sender (get farm-address visit)) err-unauthorized)
        (map-set visit-registrations {visit-id: visit-id, member: member}
            (merge registration {attended: true}))
        (map-set member-stats member
            (merge member-info {farm-visits-attended: (+ (get farm-visits-attended member-info) u1)}))
        (ok true)
    )
)

;; Recipe Sharing
(define-public (add-recipe
    (title (string-ascii 100))
    (ingredients (string-ascii 500))
    (instructions (string-ascii 1000))
    (season (string-ascii 20))
    (category (string-ascii 50))
    (prep-time uint))
    (let
        ((new-id (+ (var-get recipe-id-nonce) u1)))
        (map-set recipes new-id {
            title: title,
            contributor: tx-sender,
            ingredients: ingredients,
            instructions: instructions,
            season: season,
            category: category,
            prep-time: prep-time,
            rating-sum: u0,
            rating-count: u0
        })
        (var-set recipe-id-nonce new-id)
        (ok new-id)
    )
)

(define-public (rate-recipe (recipe-id uint) (rating uint))
    (let
        ((recipe (unwrap! (map-get? recipes recipe-id) err-not-found)))
        (asserts! (<= rating u5) err-unauthorized)
        (ok (map-set recipes recipe-id
            (merge recipe {
                rating-sum: (+ (get rating-sum recipe) rating),
                rating-count: (+ (get rating-count recipe) u1)
            })))
    )
)

;; Feedback Collection
(define-public (submit-feedback
    (event-id uint)
    (event-type (string-ascii 20))
    (rating uint)
    (comments (string-ascii 500)))
    (let
        ((new-id (+ (var-get feedback-id-nonce) u1)))
        (asserts! (<= rating u5) err-unauthorized)
        (map-set feedback-records new-id {
            event-id: event-id,
            event-type: event-type,
            member: tx-sender,
            rating: rating,
            comments: comments,
            submission-date: stacks-block-height
        })
        (var-set feedback-id-nonce new-id)
        (ok new-id)
    )
)

;; Resource Sharing
(define-public (upload-resource
    (title (string-ascii 100))
    (resource-type (string-ascii 50))
    (content-url (string-ascii 200))
    (category (string-ascii 50)))
    (let
        ((resource-id (+ (var-get feedback-id-nonce) u1)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-some (map-get? expert-registry tx-sender))) err-unauthorized)
        (ok (map-set educational-resources resource-id {
            title: title,
            resource-type: resource-type,
            content-url: content-url,
            category: category,
            uploader: tx-sender,
            upload-date: stacks-block-height,
            access-count: u0
        }))
    )
)

(define-public (increment-resource-access (resource-id uint))
    (let
        ((resource (unwrap! (map-get? educational-resources resource-id) err-not-found)))
        (ok (map-set educational-resources resource-id
            (merge resource {access-count: (+ (get access-count resource) u1)})))
    )
)

;; Member Status Management
(define-public (update-member-status (active bool))
    (let
        ((member-info (default-to
            {workshops-attended: u0, farm-visits-attended: u0, total-participation-hours: u0, member-since: stacks-block-height, active-status: true}
            (map-get? member-stats tx-sender))))
        (ok (map-set member-stats tx-sender
            (merge member-info {active-status: active})))
    )
)


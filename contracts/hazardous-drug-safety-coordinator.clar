;; Hospital Pharmacy Hazardous Drug Handling
;; Implements handling procedures, conducts surface testing, trains personnel,
;; monitors exposure, and ensures USP 800 compliance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-expired (err u105))

;; Data Variables
(define-data-var coordinator-counter uint u0)
(define-data-var procedure-counter uint u0)
(define-data-var test-counter uint u0)
(define-data-var training-counter uint u0)
(define-data-var exposure-counter uint u0)

;; Data Maps

;; Safety Coordinators
(define-map coordinators
  { coordinator-id: uint }
  {
    principal: principal,
    name: (string-ascii 100),
    certification: (string-ascii 100),
    certification-expiry: uint,
    active: bool,
    registered-at: uint
  }
)

(define-map coordinator-principals
  { principal: principal }
  { coordinator-id: uint }
)

;; Handling Procedures
(define-map handling-procedures
  { procedure-id: uint }
  {
    drug-name: (string-ascii 100),
    hazard-level: (string-ascii 20),
    ppe-required: (string-ascii 200),
    handling-steps: (string-ascii 500),
    created-by: uint,
    version: uint,
    active: bool,
    created-at: uint,
    updated-at: uint
  }
)

;; Surface Wipe Tests
(define-map wipe-tests
  { test-id: uint }
  {
    location: (string-ascii 100),
    drug-tested: (string-ascii 100),
    result: (string-ascii 50),
    contamination-level: uint,
    action-required: bool,
    corrective-action: (string-ascii 300),
    tested-by: uint,
    test-date: uint,
    followup-date: uint
  }
)

;; Training Records
(define-map training-records
  { training-id: uint }
  {
    employee-principal: principal,
    employee-name: (string-ascii 100),
    training-type: (string-ascii 50),
    training-date: uint,
    competency-score: uint,
    passed: bool,
    trainer: uint,
    expiry-date: uint,
    notes: (string-ascii 200)
  }
)

;; Exposure Events
(define-map exposure-events
  { exposure-id: uint }
  {
    employee-principal: principal,
    drug-involved: (string-ascii 100),
    exposure-type: (string-ascii 50),
    severity: (string-ascii 20),
    description: (string-ascii 300),
    root-cause: (string-ascii 200),
    corrective-action: (string-ascii 300),
    reported-by: uint,
    incident-date: uint,
    investigation-complete: bool
  }
)

;; Employee Training Status
(define-map employee-training-status
  { employee-principal: principal }
  {
    initial-training-complete: bool,
    last-training-date: uint,
    next-due-date: uint,
    total-trainings: uint,
    current-status: (string-ascii 20)
  }
)

;; Public Functions

;; Register Safety Coordinator
(define-public (register-coordinator (name (string-ascii 100)) (certification (string-ascii 100)) (expiry-date uint))
  (let
    (
      (coordinator-id (+ (var-get coordinator-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? coordinator-principals { principal: tx-sender })) err-already-exists)
    (asserts! (> expiry-date block-height) err-invalid-data)
    
    (map-set coordinators
      { coordinator-id: coordinator-id }
      {
        principal: tx-sender,
        name: name,
        certification: certification,
        certification-expiry: expiry-date,
        active: true,
        registered-at: block-height
      }
    )
    
    (map-set coordinator-principals
      { principal: tx-sender }
      { coordinator-id: coordinator-id }
    )
    
    (var-set coordinator-counter coordinator-id)
    (ok coordinator-id)
  )
)

;; Create Handling Procedure
(define-public (create-handling-procedure 
    (drug-name (string-ascii 100))
    (hazard-level (string-ascii 20))
    (ppe-required (string-ascii 200))
    (handling-steps (string-ascii 500))
  )
  (let
    (
      (procedure-id (+ (var-get procedure-counter) u1))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    
    (map-set handling-procedures
      { procedure-id: procedure-id }
      {
        drug-name: drug-name,
        hazard-level: hazard-level,
        ppe-required: ppe-required,
        handling-steps: handling-steps,
        created-by: coordinator-id,
        version: u1,
        active: true,
        created-at: block-height,
        updated-at: block-height
      }
    )
    
    (var-set procedure-counter procedure-id)
    (ok procedure-id)
  )
)

;; Conduct Surface Wipe Test
(define-public (conduct-wipe-test
    (location (string-ascii 100))
    (drug-tested (string-ascii 100))
    (result (string-ascii 50))
    (contamination-level uint)
    (action-required bool)
    (corrective-action (string-ascii 300))
  )
  (let
    (
      (test-id (+ (var-get test-counter) u1))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
      (followup-date (if action-required (+ block-height u4320) u0))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    
    (map-set wipe-tests
      { test-id: test-id }
      {
        location: location,
        drug-tested: drug-tested,
        result: result,
        contamination-level: contamination-level,
        action-required: action-required,
        corrective-action: corrective-action,
        tested-by: coordinator-id,
        test-date: block-height,
        followup-date: followup-date
      }
    )
    
    (var-set test-counter test-id)
    (ok test-id)
  )
)

;; Record Training
(define-public (record-training
    (employee-principal principal)
    (employee-name (string-ascii 100))
    (training-type (string-ascii 50))
    (competency-score uint)
    (notes (string-ascii 200))
  )
  (let
    (
      (training-id (+ (var-get training-counter) u1))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
      (passed (>= competency-score u80))
      (expiry-date (+ block-height u52560))
      (current-status (default-to 
        { initial-training-complete: false, last-training-date: u0, next-due-date: u0, total-trainings: u0, current-status: "not-trained" }
        (map-get? employee-training-status { employee-principal: employee-principal })
      ))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    (asserts! (<= competency-score u100) err-invalid-data)
    
    (map-set training-records
      { training-id: training-id }
      {
        employee-principal: employee-principal,
        employee-name: employee-name,
        training-type: training-type,
        training-date: block-height,
        competency-score: competency-score,
        passed: passed,
        trainer: coordinator-id,
        expiry-date: expiry-date,
        notes: notes
      }
    )
    
    (map-set employee-training-status
      { employee-principal: employee-principal }
      {
        initial-training-complete: true,
        last-training-date: block-height,
        next-due-date: expiry-date,
        total-trainings: (+ (get total-trainings current-status) u1),
        current-status: (if passed "certified" "needs-retraining")
      }
    )
    
    (var-set training-counter training-id)
    (ok training-id)
  )
)

;; Report Exposure Event
(define-public (report-exposure
    (employee-principal principal)
    (drug-involved (string-ascii 100))
    (exposure-type (string-ascii 50))
    (severity (string-ascii 20))
    (description (string-ascii 300))
  )
  (let
    (
      (exposure-id (+ (var-get exposure-counter) u1))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    
    (map-set exposure-events
      { exposure-id: exposure-id }
      {
        employee-principal: employee-principal,
        drug-involved: drug-involved,
        exposure-type: exposure-type,
        severity: severity,
        description: description,
        root-cause: "",
        corrective-action: "",
        reported-by: coordinator-id,
        incident-date: block-height,
        investigation-complete: false
      }
    )
    
    (var-set exposure-counter exposure-id)
    (ok exposure-id)
  )
)

;; Complete Exposure Investigation
(define-public (complete-exposure-investigation
    (exposure-id uint)
    (root-cause (string-ascii 200))
    (corrective-action (string-ascii 300))
  )
  (let
    (
      (exposure-data (unwrap! (map-get? exposure-events { exposure-id: exposure-id }) err-not-found))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    (asserts! (not (get investigation-complete exposure-data)) err-invalid-data)
    
    (map-set exposure-events
      { exposure-id: exposure-id }
      (merge exposure-data {
        root-cause: root-cause,
        corrective-action: corrective-action,
        investigation-complete: true
      })
    )
    (ok true)
  )
)

;; Update Procedure
(define-public (update-handling-procedure
    (procedure-id uint)
    (ppe-required (string-ascii 200))
    (handling-steps (string-ascii 500))
  )
  (let
    (
      (procedure-data (unwrap! (map-get? handling-procedures { procedure-id: procedure-id }) err-not-found))
      (coordinator-ref (unwrap! (map-get? coordinator-principals { principal: tx-sender }) err-unauthorized))
      (coordinator-id (get coordinator-id coordinator-ref))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-unauthorized))
    )
    (asserts! (get active coordinator-data) err-unauthorized)
    (asserts! (get active procedure-data) err-invalid-data)
    
    (map-set handling-procedures
      { procedure-id: procedure-id }
      (merge procedure-data {
        ppe-required: ppe-required,
        handling-steps: handling-steps,
        version: (+ (get version procedure-data) u1),
        updated-at: block-height
      })
    )
    (ok true)
  )
)

;; Deactivate Coordinator
(define-public (deactivate-coordinator (coordinator-id uint))
  (let
    (
      (coordinator-data (unwrap! (map-get? coordinators { coordinator-id: coordinator-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set coordinators
      { coordinator-id: coordinator-id }
      (merge coordinator-data { active: false })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get Coordinator by Principal
(define-read-only (get-coordinator-by-principal (principal-address principal))
  (match (map-get? coordinator-principals { principal: principal-address })
    coordinator-ref (map-get? coordinators { coordinator-id: (get coordinator-id coordinator-ref) })
    none
  )
)

;; Get Coordinator
(define-read-only (get-coordinator (coordinator-id uint))
  (map-get? coordinators { coordinator-id: coordinator-id })
)

;; Get Handling Procedure
(define-read-only (get-handling-procedure (procedure-id uint))
  (map-get? handling-procedures { procedure-id: procedure-id })
)

;; Get Wipe Test
(define-read-only (get-wipe-test (test-id uint))
  (map-get? wipe-tests { test-id: test-id })
)

;; Get Training Record
(define-read-only (get-training-record (training-id uint))
  (map-get? training-records { training-id: training-id })
)

;; Get Exposure Event
(define-read-only (get-exposure-event (exposure-id uint))
  (map-get? exposure-events { exposure-id: exposure-id })
)

;; Get Employee Training Status
(define-read-only (get-employee-status (employee-principal principal))
  (map-get? employee-training-status { employee-principal: employee-principal })
)

;; Get Counters
(define-read-only (get-coordinator-count)
  (ok (var-get coordinator-counter))
)

(define-read-only (get-procedure-count)
  (ok (var-get procedure-counter))
)

(define-read-only (get-test-count)
  (ok (var-get test-counter))
)

(define-read-only (get-training-count)
  (ok (var-get training-counter))
)

(define-read-only (get-exposure-count)
  (ok (var-get exposure-counter))
)

;; Check Compliance Status
(define-read-only (check-compliance-status)
  (ok {
    total-coordinators: (var-get coordinator-counter),
    total-procedures: (var-get procedure-counter),
    total-tests: (var-get test-counter),
    total-trainings: (var-get training-counter),
    total-exposures: (var-get exposure-counter),
    contract-owner: contract-owner
  })
)


;; title: hazardous-drug-safety-coordinator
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


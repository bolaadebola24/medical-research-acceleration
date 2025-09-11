;; Patient Recruitment and Enrollment Optimization Smart Contract
;; Streamlines patient identification and recruitment processes
;; Manages eligibility criteria and matching algorithms
;; Handles consent management for clinical trial participation

;; ===========================================
;; CONSTANTS
;; ===========================================
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-DATA (err u400))
(define-constant ERR-PATIENT-NOT-ELIGIBLE (err u422))
(define-constant ERR-TRIAL-FULL (err u507))
(define-constant ERR-ENROLLMENT-CLOSED (err u423))
(define-constant ERR-CONSENT-REQUIRED (err u406))
(define-constant ERR-DUPLICATE-ENROLLMENT (err u409))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-PATIENTS u50000)
(define-constant MAX-TRIALS u2000)
(define-constant MAX-RECRUITMENT-SITES u200)

;; Patient enrollment statuses
(define-constant ENROLLMENT-SCREENING "screening")
(define-constant ENROLLMENT-ENROLLED "enrolled")
(define-constant ENROLLMENT-REJECTED "rejected")
(define-constant ENROLLMENT-WITHDRAWN "withdrawn")
(define-constant ENROLLMENT-COMPLETED "completed")

;; Trial statuses
(define-constant TRIAL-PLANNING "planning")
(define-constant TRIAL-RECRUITING "recruiting")
(define-constant TRIAL-ACTIVE "active")
(define-constant TRIAL-SUSPENDED "suspended")
(define-constant TRIAL-COMPLETED "completed")

;; Consent types
(define-constant CONSENT-INFORMED "informed")
(define-constant CONSENT-DATA-SHARING "data-sharing")
(define-constant CONSENT-GENETIC-TESTING "genetic-testing")
(define-constant CONSENT-FOLLOWUP "followup")

;; ===========================================
;; DATA VARIABLES
;; ===========================================
(define-data-var total-patients uint u0)
(define-data-var total-trials uint u0)
(define-data-var total-enrollments uint u0)
(define-data-var contract-paused bool false)
(define-data-var recruitment-active bool true)

;; ===========================================
;; DATA MAPS
;; ===========================================

;; Patient profiles for recruitment
(define-map patient-profiles
    { patient-id: (string-ascii 64) }
    {
        demographics: {
            age: uint,
            gender: (string-ascii 16),
            location: (string-ascii 64),
            ethnicity: (string-ascii 32)
        },
        medical-conditions: (list 15 (string-ascii 32)),
        medications: (list 20 (string-ascii 32)),
        allergies: (list 10 (string-ascii 32)),
        previous-trials: (list 5 (string-ascii 64)),
        recruitment-preferences: {
            max-travel-distance: uint,
            preferred-contact: (string-ascii 16),
            availability: (string-ascii 32)
        },
        registration-date: uint,
        consent-status: (string-ascii 16),
        privacy-level: (string-ascii 16),
        recruited-by: (optional principal)
    }
)

;; Clinical trial registry
(define-map clinical-trials
    { trial-id: (string-ascii 64) }
    {
        title: (string-utf8 256),
        sponsor: (string-utf8 128),
        principal-investigator: principal,
        phase: (string-ascii 16),
        study-type: (string-ascii 32),
        indication: (string-ascii 64),
        target-enrollment: uint,
        current-enrollment: uint,
        recruitment-sites: (list 10 (string-ascii 64)),
        inclusion-criteria: (list 20 (string-ascii 64)),
        exclusion-criteria: (list 20 (string-ascii 64)),
        start-date: uint,
        estimated-completion: uint,
        status: (string-ascii 16),
        recruitment-budget: uint,
        incentive-amount: uint
    }
)

;; Patient-trial matches
(define-map patient-trial-matches
    { match-id: uint }
    {
        patient-id: (string-ascii 64),
        trial-id: (string-ascii 64),
        match-score: uint,
        matching-criteria: (list 10 (string-ascii 32)),
        calculated-at: uint,
        contacted: bool,
        response-status: (string-ascii 16),
        screening-scheduled: (optional uint),
        notes: (string-utf8 512)
    }
)

;; Patient enrollments
(define-map patient-enrollments
    { enrollment-id: uint }
    {
        patient-id: (string-ascii 64),
        trial-id: (string-ascii 64),
        site-id: (string-ascii 64),
        enrollment-date: uint,
        screening-date: (optional uint),
        enrollment-status: (string-ascii 16),
        consent-forms: (list 10 (string-ascii 32)),
        randomization-arm: (optional (string-ascii 32)),
        withdrawn-reason: (optional (string-utf8 256)),
        completion-date: (optional uint),
        adverse-events: uint,
        protocol-deviations: uint
    }
)

;; Recruitment campaigns
(define-map recruitment-campaigns
    { campaign-id: (string-ascii 64) }
    {
        trial-id: (string-ascii 64),
        campaign-type: (string-ascii 32),
        target-demographics: (string-utf8 256),
        messaging: (string-utf8 512),
        budget-allocated: uint,
        budget-spent: uint,
        launch-date: uint,
        end-date: uint,
        responses-received: uint,
        qualified-leads: uint,
        successful-enrollments: uint,
        roi-score: uint
    }
)

;; Recruitment sites
(define-map recruitment-sites
    { site-id: (string-ascii 64) }
    {
        name: (string-utf8 128),
        location: (string-ascii 64),
        site-type: (string-ascii 32),
        contact-person: principal,
        capacity: uint,
        current-trials: (list 10 (string-ascii 64)),
        performance-metrics: {
            enrollment-rate: uint,
            retention-rate: uint,
            screening-to-enrollment: uint,
            protocol-compliance: uint
        },
        certification-level: (string-ascii 16),
        active: bool
    }
)

;; Patient consent records
(define-map patient-consents
    { consent-id: uint }
    {
        patient-id: (string-ascii 64),
        trial-id: (string-ascii 64),
        consent-type: (string-ascii 32),
        consent-version: (string-ascii 16),
        granted-at: uint,
        expires-at: (optional uint),
        witnessed-by: (optional principal),
        revoked: bool,
        revoked-at: (optional uint),
        digital-signature: (string-ascii 128),
        consent-document-hash: (string-ascii 64)
    }
)

;; Recruitment analytics
(define-map recruitment-analytics
    { analytics-id: uint }
    {
        trial-id: (string-ascii 64),
        period-start: uint,
        period-end: uint,
        metrics: {
            total-contacts: uint,
            screening-rate: uint,
            enrollment-rate: uint,
            dropout-rate: uint,
            cost-per-enrollment: uint,
            time-to-enrollment: uint
        },
        demographic-breakdown: (string-utf8 512),
        optimization-recommendations: (string-utf8 1024)
    }
)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-patient-registered (patient-id (string-ascii 64)))
    (is-some (map-get? patient-profiles { patient-id: patient-id }))
)

(define-private (is-trial-active (trial-id (string-ascii 64)))
    (match (map-get? clinical-trials { trial-id: trial-id })
        trial (or 
            (is-eq (get status trial) TRIAL-RECRUITING)
            (is-eq (get status trial) TRIAL-ACTIVE)
        )
        false
    )
)

(define-private (is-trial-investigator (trial-id (string-ascii 64)))
    (match (map-get? clinical-trials { trial-id: trial-id })
        trial (is-eq tx-sender (get principal-investigator trial))
        false
    )
)

(define-private (can-modify-trial (trial-id (string-ascii 64)))
    (or 
        (is-contract-owner)
        (is-trial-investigator trial-id)
    )
)

(define-private (get-next-enrollment-id)
    (let ((current-id (var-get total-enrollments)))
        (var-set total-enrollments (+ current-id u1))
        (+ current-id u1)
    )
)

(define-private (get-next-match-id)
    (let ((current-id (+ (var-get total-enrollments) u1)))
        (+ current-id u1)
    )
)

(define-private (check-trial-capacity (trial-id (string-ascii 64)))
    (match (map-get? clinical-trials { trial-id: trial-id })
        trial (< (get current-enrollment trial) (get target-enrollment trial))
        false
    )
)

(define-private (calculate-match-score 
    (patient-conditions (list 15 (string-ascii 32)))
    (inclusion-criteria (list 20 (string-ascii 64)))
)
    ;; Simplified matching algorithm - returns a fixed score for demonstration
    (let ((conditions-count (len patient-conditions))
          (criteria-count (len inclusion-criteria)))
        (if (and (> conditions-count u0) (> criteria-count u0))
            u75  ;; Return fixed 75% match score for demonstration
            u0
        )
    )
)

(define-private (patient-meets-inclusion (patient-id (string-ascii 64)) (trial-id (string-ascii 64)))
    (match (map-get? patient-profiles { patient-id: patient-id })
        patient 
        (match (map-get? clinical-trials { trial-id: trial-id })
            trial 
            (> (calculate-match-score 
                (get medical-conditions patient) 
                (get inclusion-criteria trial)
            ) u50)
            false
        )
        false
    )
)

(define-private (has-valid-consent (patient-id (string-ascii 64)) (trial-id (string-ascii 64)))
    ;; Simplified consent check - would be more comprehensive in production
    (match (map-get? patient-profiles { patient-id: patient-id })
        patient (is-eq (get consent-status patient) "active")
        false
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Register patient profile for recruitment
(define-public (register-patient-profile
    (patient-id (string-ascii 64))
    (age uint)
    (gender (string-ascii 16))
    (location (string-ascii 64))
    (ethnicity (string-ascii 32))
    (medical-conditions (list 15 (string-ascii 32)))
    (medications (list 20 (string-ascii 32)))
    (allergies (list 10 (string-ascii 32)))
    (max-travel-distance uint)
    (preferred-contact (string-ascii 16))
    (privacy-level (string-ascii 16))
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
        (asserts! (< (var-get total-patients) MAX-PATIENTS) ERR-INVALID-DATA)
        (asserts! (not (is-patient-registered patient-id)) ERR-DUPLICATE-ENROLLMENT)
        (asserts! (> age u17) ERR-INVALID-DATA) ;; Must be 18 or older
        
        (map-set patient-profiles
            { patient-id: patient-id }
            {
                demographics: {
                    age: age,
                    gender: gender,
                    location: location,
                    ethnicity: ethnicity
                },
                medical-conditions: medical-conditions,
                medications: medications,
                allergies: allergies,
                previous-trials: (list),
                recruitment-preferences: {
                    max-travel-distance: max-travel-distance,
                    preferred-contact: preferred-contact,
                    availability: "flexible"
                },
                registration-date: block-height,
                consent-status: "pending",
                privacy-level: privacy-level,
                recruited-by: none
            }
        )
        
        (var-set total-patients (+ (var-get total-patients) u1))
        (ok patient-id)
    )
)

;; Register a clinical trial
(define-public (register-clinical-trial
    (trial-id (string-ascii 64))
    (title (string-utf8 256))
    (sponsor (string-utf8 128))
    (phase (string-ascii 16))
    (study-type (string-ascii 32))
    (indication (string-ascii 64))
    (target-enrollment uint)
    (site-list (list 10 (string-ascii 64)))
    (inclusion-criteria (list 20 (string-ascii 64)))
    (exclusion-criteria (list 20 (string-ascii 64)))
    (estimated-duration uint)
    (recruitment-budget uint)
    (incentive-amount uint)
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
        (asserts! (< (var-get total-trials) MAX-TRIALS) ERR-INVALID-DATA)
        (asserts! (is-none (map-get? clinical-trials { trial-id: trial-id })) ERR-DUPLICATE-ENROLLMENT)
        (asserts! (> target-enrollment u0) ERR-INVALID-DATA)
        
        (map-set clinical-trials
            { trial-id: trial-id }
            {
                title: title,
                sponsor: sponsor,
                principal-investigator: tx-sender,
                phase: phase,
                study-type: study-type,
                indication: indication,
                target-enrollment: target-enrollment,
                current-enrollment: u0,
                recruitment-sites: site-list,
                inclusion-criteria: inclusion-criteria,
                exclusion-criteria: exclusion-criteria,
                start-date: block-height,
                estimated-completion: (+ block-height estimated-duration),
                status: TRIAL-PLANNING,
                recruitment-budget: recruitment-budget,
                incentive-amount: incentive-amount
            }
        )
        
        (var-set total-trials (+ (var-get total-trials) u1))
        (ok trial-id)
    )
)

;; Match patients to clinical trials
(define-public (match-patient-to-trials
    (patient-id (string-ascii 64))
    (max-matches uint)
)
    (let (
        (patient (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (match-id (get-next-match-id))
    )
        (asserts! (is-patient-registered patient-id) ERR-NOT-FOUND)
        (asserts! (<= max-matches u10) ERR-INVALID-DATA)
        
        ;; In a real implementation, this would iterate through trials and calculate matches
        ;; For demonstration, we'll create a sample match record
        (map-set patient-trial-matches
            { match-id: match-id }
            {
                patient-id: patient-id,
                trial-id: "SAMPLE-TRIAL-001",
                match-score: u85,
                matching-criteria: (list "condition1" "age-eligible"),
                calculated-at: block-height,
                contacted: false,
                response-status: "pending",
                screening-scheduled: none,
                notes: u"High match score based on medical conditions"
            }
        )
        
        (ok match-id)
    )
)

;; Process patient enrollment
(define-public (enroll-patient
    (patient-id (string-ascii 64))
    (trial-id (string-ascii 64))
    (site-id (string-ascii 64))
    (consent-forms (list 10 (string-ascii 32)))
)
    (let (
        (enrollment-id (get-next-enrollment-id))
        (trial (unwrap! (map-get? clinical-trials { trial-id: trial-id }) ERR-NOT-FOUND))
    )
        (asserts! (can-modify-trial trial-id) ERR-UNAUTHORIZED)
        (asserts! (is-patient-registered patient-id) ERR-NOT-FOUND)
        (asserts! (patient-meets-inclusion patient-id trial-id) ERR-PATIENT-NOT-ELIGIBLE)
        (asserts! (has-valid-consent patient-id trial-id) ERR-CONSENT-REQUIRED)
        (asserts! (check-trial-capacity trial-id) ERR-TRIAL-FULL)
        (asserts! (is-trial-active trial-id) ERR-ENROLLMENT-CLOSED)
        
        (map-set patient-enrollments
            { enrollment-id: enrollment-id }
            {
                patient-id: patient-id,
                trial-id: trial-id,
                site-id: site-id,
                enrollment-date: block-height,
                screening-date: none,
                enrollment-status: ENROLLMENT-SCREENING,
                consent-forms: consent-forms,
                randomization-arm: none,
                withdrawn-reason: none,
                completion-date: none,
                adverse-events: u0,
                protocol-deviations: u0
            }
        )
        
        ;; Update trial enrollment count
        (map-set clinical-trials
            { trial-id: trial-id }
            (merge trial {
                current-enrollment: (+ (get current-enrollment trial) u1)
            })
        )
        
        (ok enrollment-id)
    )
)

;; Grant patient consent
(define-public (grant-patient-consent
    (patient-id (string-ascii 64))
    (trial-id (string-ascii 64))
    (consent-type (string-ascii 32))
    (consent-version (string-ascii 16))
    (digital-signature (string-ascii 128))
    (consent-document-hash (string-ascii 64))
    (validity-period (optional uint))
)
    (let (
        (consent-id (get-next-enrollment-id))
        (expires-at (match validity-period
            duration (some (+ block-height duration))
            none
        ))
    )
        (asserts! (is-patient-registered patient-id) ERR-NOT-FOUND)
        
        (map-set patient-consents
            { consent-id: consent-id }
            {
                patient-id: patient-id,
                trial-id: trial-id,
                consent-type: consent-type,
                consent-version: consent-version,
                granted-at: block-height,
                expires-at: expires-at,
                witnessed-by: (some tx-sender),
                revoked: false,
                revoked-at: none,
                digital-signature: digital-signature,
                consent-document-hash: consent-document-hash
            }
        )
        
        ;; Update patient consent status
        (match (map-get? patient-profiles { patient-id: patient-id })
            patient 
            (map-set patient-profiles
                { patient-id: patient-id }
                (merge patient { consent-status: "active" })
            )
            false
        )
        
        (ok consent-id)
    )
)

;; Update enrollment status
(define-public (update-enrollment-status
    (enrollment-id uint)
    (new-status (string-ascii 16))
    (notes (string-utf8 512))
)
    (let (
        (enrollment (unwrap! (map-get? patient-enrollments { enrollment-id: enrollment-id }) ERR-NOT-FOUND))
    )
        (asserts! (can-modify-trial (get trial-id enrollment)) ERR-UNAUTHORIZED)
        
        (map-set patient-enrollments
            { enrollment-id: enrollment-id }
            (merge enrollment { enrollment-status: new-status })
        )
        
        (ok true)
    )
)

;; Create recruitment campaign
(define-public (create-recruitment-campaign
    (campaign-id (string-ascii 64))
    (trial-id (string-ascii 64))
    (campaign-type (string-ascii 32))
    (target-demographics (string-utf8 256))
    (messaging (string-utf8 512))
    (budget-allocated uint)
    (duration uint)
)
    (begin
        (asserts! (can-modify-trial trial-id) ERR-UNAUTHORIZED)
        (asserts! (> budget-allocated u0) ERR-INVALID-DATA)
        (asserts! (> duration u0) ERR-INVALID-DATA)
        
        (map-set recruitment-campaigns
            { campaign-id: campaign-id }
            {
                trial-id: trial-id,
                campaign-type: campaign-type,
                target-demographics: target-demographics,
                messaging: messaging,
                budget-allocated: budget-allocated,
                budget-spent: u0,
                launch-date: block-height,
                end-date: (+ block-height duration),
                responses-received: u0,
                qualified-leads: u0,
                successful-enrollments: u0,
                roi-score: u0
            }
        )
        
        (ok campaign-id)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get patient profile
(define-read-only (get-patient-profile (patient-id (string-ascii 64)))
    (map-get? patient-profiles { patient-id: patient-id })
)

;; Get clinical trial information
(define-read-only (get-clinical-trial (trial-id (string-ascii 64)))
    (map-get? clinical-trials { trial-id: trial-id })
)

;; Get patient enrollment
(define-read-only (get-patient-enrollment (enrollment-id uint))
    (map-get? patient-enrollments { enrollment-id: enrollment-id })
)

;; Get patient-trial match
(define-read-only (get-patient-trial-match (match-id uint))
    (map-get? patient-trial-matches { match-id: match-id })
)

;; Get recruitment campaign
(define-read-only (get-recruitment-campaign (campaign-id (string-ascii 64)))
    (map-get? recruitment-campaigns { campaign-id: campaign-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-patients: (var-get total-patients),
        total-trials: (var-get total-trials),
        total-enrollments: (var-get total-enrollments),
        contract-paused: (var-get contract-paused),
        recruitment-active: (var-get recruitment-active)
    }
)

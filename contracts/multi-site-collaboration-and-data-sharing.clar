;; Multi-Site Collaboration and Data Sharing Smart Contract
;; Facilitates secure data sharing between research institutions
;; Manages research protocol standardization and compliance
;; Handles inter-institutional agreements and data access permissions

;; ===========================================
;; CONSTANTS
;; ===========================================
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-DATA (err u400))
(define-constant ERR-SITE-NOT-REGISTERED (err u403))
(define-constant ERR-COLLABORATION-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u407))
(define-constant ERR-PROTOCOL-LOCKED (err u423))
(define-constant ERR-DATA-SHARING-DENIED (err u406))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-RESEARCH-SITES u500)
(define-constant MAX-COLLABORATIONS u1000)
(define-constant MAX-PROTOCOLS-PER-SITE u50)

;; Research site types
(define-constant SITE-TYPE-ACADEMIC "academic")
(define-constant SITE-TYPE-HOSPITAL "hospital")
(define-constant SITE-TYPE-CRO "cro")
(define-constant SITE-TYPE-PHARMA "pharma")

;; Collaboration statuses
(define-constant COLLAB-STATUS-PROPOSED "proposed")
(define-constant COLLAB-STATUS-ACTIVE "active")
(define-constant COLLAB-STATUS-SUSPENDED "suspended")
(define-constant COLLAB-STATUS-COMPLETED "completed")

;; Protocol phases
(define-constant PHASE-PRECLINICAL "preclinical")
(define-constant PHASE-I "phase1")
(define-constant PHASE-II "phase2")
(define-constant PHASE-III "phase3")
(define-constant PHASE-IV "phase4")

;; ===========================================
;; DATA VARIABLES
;; ===========================================
(define-data-var total-research-sites uint u0)
(define-data-var total-collaborations uint u0)
(define-data-var total-protocols uint u0)
(define-data-var contract-paused bool false)
(define-data-var emergency-mode bool false)

;; ===========================================
;; DATA MAPS
;; ===========================================

;; Research site registry
(define-map research-sites
    { site-id: (string-ascii 64) }
    {
        name: (string-utf8 256),
        site-type: (string-ascii 32),
        principal-investigator: principal,
        institution: (string-utf8 256),
        accreditation: (string-ascii 64),
        registration-date: uint,
        status: (string-ascii 16),
        specializations: (list 10 (string-ascii 64)),
        contact-info: (string-utf8 512),
        compliance-score: uint
    }
)

;; Research protocols
(define-map research-protocols
    { protocol-id: (string-ascii 64) }
    {
        title: (string-utf8 256),
        lead-site: (string-ascii 64),
        principal-investigator: principal,
        study-phase: (string-ascii 16),
        study-type: (string-ascii 32),
        target-enrollment: uint,
        estimated-duration: uint,
        created-date: uint,
        status: (string-ascii 16),
        irb-approval: bool,
        regulatory-approval: (optional (string-ascii 64)),
        budget-total: uint
    }
)

;; Multi-site collaborations
(define-map collaborations
    { collaboration-id: uint }
    {
        protocol-id: (string-ascii 64),
        lead-site: (string-ascii 64),
        participating-sites: (list 20 (string-ascii 64)),
        collaboration-type: (string-ascii 32),
        data-sharing-level: (string-ascii 16),
        start-date: uint,
        end-date: uint,
        status: (string-ascii 16),
        agreement-terms: (string-utf8 1024),
        budget-distribution: (string-utf8 512),
        milestones: (list 10 (string-ascii 128))
    }
)

;; Data sharing permissions
(define-map data-sharing-permissions
    { source-site: (string-ascii 64), target-site: (string-ascii 64), protocol-id: (string-ascii 64) }
    {
        permission-level: (string-ascii 16),
        granted-by: principal,
        granted-at: uint,
        expires-at: uint,
        data-types: (list 15 (string-ascii 32)),
        conditions: (string-utf8 512),
        access-count: uint,
        last-accessed: (optional uint)
    }
)

;; Research data registry
(define-map research-data
    { data-id: (string-ascii 64) }
    {
        protocol-id: (string-ascii 64),
        site-id: (string-ascii 64),
        data-type: (string-ascii 32),
        data-hash: (string-ascii 64),
        metadata: (string-utf8 512),
        collection-date: uint,
        quality-score: uint,
        encryption-key-hash: (string-ascii 64),
        access-level: (string-ascii 16),
        validated: bool
    }
)

;; Site administrators
(define-map site-administrators
    { site-id: (string-ascii 64), admin: principal }
    {
        role: (string-ascii 32),
        permissions: (list 10 (string-ascii 32)),
        assigned-at: uint,
        assigned-by: principal
    }
)

;; Collaboration audit log
(define-map collaboration-audit
    { audit-id: uint }
    {
        collaboration-id: uint,
        action: (string-ascii 32),
        actor: principal,
        timestamp: uint,
        details: (string-utf8 512),
        data-accessed: (optional (string-ascii 64))
    }
)

;; Protocol amendments
(define-map protocol-amendments
    { amendment-id: uint }
    {
        protocol-id: (string-ascii 64),
        amendment-type: (string-ascii 32),
        description: (string-utf8 512),
        proposed-by: principal,
        proposed-at: uint,
        approved-sites: (list 20 (string-ascii 64)),
        status: (string-ascii 16),
        effective-date: (optional uint)
    }
)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-site-registered (site-id (string-ascii 64)))
    (is-some (map-get? research-sites { site-id: site-id }))
)

(define-private (is-site-admin (site-id (string-ascii 64)))
    (is-some (map-get? site-administrators { site-id: site-id, admin: tx-sender }))
)

(define-private (is-protocol-lead (protocol-id (string-ascii 64)))
    (match (map-get? research-protocols { protocol-id: protocol-id })
        protocol (is-eq tx-sender (get principal-investigator protocol))
        false
    )
)

(define-private (can-modify-protocol (protocol-id (string-ascii 64)))
    (or 
        (is-contract-owner)
        (is-protocol-lead protocol-id)
    )
)

(define-private (get-next-collaboration-id)
    (let ((current-id (var-get total-collaborations)))
        (var-set total-collaborations (+ current-id u1))
        (+ current-id u1)
    )
)

(define-private (get-next-audit-id)
    (let ((current-id (+ (var-get total-collaborations) u1)))
        (+ current-id u1)
    )
)

(define-private (has-data-sharing-permission 
    (source-site (string-ascii 64)) 
    (target-site (string-ascii 64)) 
    (protocol-id (string-ascii 64))
)
    (match (map-get? data-sharing-permissions { source-site: source-site, target-site: target-site, protocol-id: protocol-id })
        permission (> (get expires-at permission) block-height)
        false
    )
)

(define-private (validate-site-participation (sites (list 20 (string-ascii 64))))
    (fold check-site-registered sites true)
)

(define-private (check-site-registered (site-id (string-ascii 64)) (acc bool))
    (and acc (is-site-registered site-id))
)

(define-private (add-audit-entry 
    (collaboration-id uint) 
    (action (string-ascii 32)) 
    (details (string-utf8 512)) 
    (data-id (optional (string-ascii 64)))
)
    (let ((audit-id (get-next-audit-id)))
        (map-insert collaboration-audit
            { audit-id: audit-id }
            {
                collaboration-id: collaboration-id,
                action: action,
                actor: tx-sender,
                timestamp: block-height,
                details: details,
                data-accessed: data-id
            }
        )
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Register a new research site
(define-public (register-research-site
    (site-id (string-ascii 64))
    (name (string-utf8 256))
    (site-type (string-ascii 32))
    (institution (string-utf8 256))
    (accreditation (string-ascii 64))
    (specializations (list 10 (string-ascii 64)))
    (contact-info (string-utf8 512))
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
        (asserts! (< (var-get total-research-sites) MAX-RESEARCH-SITES) ERR-INVALID-DATA)
        (asserts! (not (is-site-registered site-id)) ERR-COLLABORATION-EXISTS)
        
        (map-set research-sites
            { site-id: site-id }
            {
                name: name,
                site-type: site-type,
                principal-investigator: tx-sender,
                institution: institution,
                accreditation: accreditation,
                registration-date: block-height,
                status: "active",
                specializations: specializations,
                contact-info: contact-info,
                compliance-score: u85
            }
        )
        
        ;; Grant admin role to site registrant
        (map-set site-administrators
            { site-id: site-id, admin: tx-sender }
            {
                role: "principal-investigator",
                permissions: (list "protocol-create" "data-share" "site-manage"),
                assigned-at: block-height,
                assigned-by: tx-sender
            }
        )
        
        (var-set total-research-sites (+ (var-get total-research-sites) u1))
        (ok site-id)
    )
)

;; Create a new research protocol
(define-public (create-research-protocol
    (protocol-id (string-ascii 64))
    (title (string-utf8 256))
    (lead-site (string-ascii 64))
    (study-phase (string-ascii 16))
    (study-type (string-ascii 32))
    (target-enrollment uint)
    (estimated-duration uint)
    (budget-total uint)
)
    (begin
        (asserts! (is-site-admin lead-site) ERR-UNAUTHORIZED)
        (asserts! (is-site-registered lead-site) ERR-SITE-NOT-REGISTERED)
        (asserts! (is-none (map-get? research-protocols { protocol-id: protocol-id })) ERR-COLLABORATION-EXISTS)
        (asserts! (> target-enrollment u0) ERR-INVALID-DATA)
        
        (map-set research-protocols
            { protocol-id: protocol-id }
            {
                title: title,
                lead-site: lead-site,
                principal-investigator: tx-sender,
                study-phase: study-phase,
                study-type: study-type,
                target-enrollment: target-enrollment,
                estimated-duration: estimated-duration,
                created-date: block-height,
                status: "draft",
                irb-approval: false,
                regulatory-approval: none,
                budget-total: budget-total
            }
        )
        
        (var-set total-protocols (+ (var-get total-protocols) u1))
        (ok protocol-id)
    )
)

;; Create multi-site collaboration
(define-public (create-collaboration
    (protocol-id (string-ascii 64))
    (participating-sites (list 20 (string-ascii 64)))
    (collaboration-type (string-ascii 32))
    (data-sharing-level (string-ascii 16))
    (duration uint)
    (agreement-terms (string-utf8 1024))
    (budget-distribution (string-utf8 512))
)
    (let (
        (collaboration-id (get-next-collaboration-id))
        (protocol (unwrap! (map-get? research-protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
    )
        (asserts! (can-modify-protocol protocol-id) ERR-UNAUTHORIZED)
        (asserts! (validate-site-participation participating-sites) ERR-SITE-NOT-REGISTERED)
        (asserts! (> duration u0) ERR-INVALID-DATA)
        
        (map-set collaborations
            { collaboration-id: collaboration-id }
            {
                protocol-id: protocol-id,
                lead-site: (get lead-site protocol),
                participating-sites: participating-sites,
                collaboration-type: collaboration-type,
                data-sharing-level: data-sharing-level,
                start-date: block-height,
                end-date: (+ block-height duration),
                status: COLLAB-STATUS-PROPOSED,
                agreement-terms: agreement-terms,
                budget-distribution: budget-distribution,
                milestones: (list)
            }
        )
        
        (add-audit-entry collaboration-id "collaboration-created" u"Collaboration created successfully" none)
        (ok collaboration-id)
    )
)

;; Grant data sharing permission
(define-public (grant-data-sharing-permission
    (source-site (string-ascii 64))
    (target-site (string-ascii 64))
    (protocol-id (string-ascii 64))
    (permission-level (string-ascii 16))
    (duration uint)
    (data-types (list 15 (string-ascii 32)))
    (conditions (string-utf8 512))
)
    (begin
        (asserts! (is-site-admin source-site) ERR-UNAUTHORIZED)
        (asserts! (is-site-registered source-site) ERR-SITE-NOT-REGISTERED)
        (asserts! (is-site-registered target-site) ERR-SITE-NOT-REGISTERED)
        (asserts! (> duration u0) ERR-INVALID-DATA)
        
        (map-set data-sharing-permissions
            { source-site: source-site, target-site: target-site, protocol-id: protocol-id }
            {
                permission-level: permission-level,
                granted-by: tx-sender,
                granted-at: block-height,
                expires-at: (+ block-height duration),
                data-types: data-types,
                conditions: conditions,
                access-count: u0,
                last-accessed: none
            }
        )
        
        (ok true)
    )
)

;; Share research data
(define-public (share-research-data
    (data-id (string-ascii 64))
    (protocol-id (string-ascii 64))
    (source-site (string-ascii 64))
    (target-site (string-ascii 64))
    (data-type (string-ascii 32))
    (data-hash (string-ascii 64))
    (metadata (string-utf8 512))
    (quality-score uint)
)
    (begin
        (asserts! (is-site-admin source-site) ERR-UNAUTHORIZED)
        (asserts! (has-data-sharing-permission source-site target-site protocol-id) ERR-DATA-SHARING-DENIED)
        (asserts! (<= quality-score u100) ERR-INVALID-DATA)
        
        (map-set research-data
            { data-id: data-id }
            {
                protocol-id: protocol-id,
                site-id: source-site,
                data-type: data-type,
                data-hash: data-hash,
                metadata: metadata,
                collection-date: block-height,
                quality-score: quality-score,
                encryption-key-hash: "encrypted",
                access-level: "restricted",
                validated: false
            }
        )
        
        ;; Update access count
        (match (map-get? data-sharing-permissions { source-site: source-site, target-site: target-site, protocol-id: protocol-id })
            permission 
            (map-set data-sharing-permissions
                { source-site: source-site, target-site: target-site, protocol-id: protocol-id }
                (merge permission {
                    access-count: (+ (get access-count permission) u1),
                    last-accessed: (some block-height)
                })
            )
            false
        )
        
        (ok data-id)
    )
)

;; Update collaboration status
(define-public (update-collaboration-status
    (collaboration-id uint)
    (new-status (string-ascii 16))
    (status-notes (string-utf8 512))
)
    (let (
        (collaboration (unwrap! (map-get? collaborations { collaboration-id: collaboration-id }) ERR-NOT-FOUND))
    )
        (asserts! (can-modify-protocol (get protocol-id collaboration)) ERR-UNAUTHORIZED)
        
        (map-set collaborations
            { collaboration-id: collaboration-id }
            (merge collaboration { status: new-status })
        )
        
        (add-audit-entry collaboration-id "status-updated" status-notes none)
        (ok true)
    )
)

;; Validate research data
(define-public (validate-research-data
    (data-id (string-ascii 64))
    (validation-result bool)
    (validation-notes (string-utf8 512))
)
    (let (
        (data (unwrap! (map-get? research-data { data-id: data-id }) ERR-NOT-FOUND))
    )
        (asserts! (is-site-admin (get site-id data)) ERR-UNAUTHORIZED)
        
        (map-set research-data
            { data-id: data-id }
            (merge data { validated: validation-result })
        )
        
        (ok validation-result)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get research site information
(define-read-only (get-research-site (site-id (string-ascii 64)))
    (map-get? research-sites { site-id: site-id })
)

;; Get research protocol information
(define-read-only (get-research-protocol (protocol-id (string-ascii 64)))
    (map-get? research-protocols { protocol-id: protocol-id })
)

;; Get collaboration information
(define-read-only (get-collaboration (collaboration-id uint))
    (map-get? collaborations { collaboration-id: collaboration-id })
)

;; Get data sharing permission
(define-read-only (get-data-sharing-permission (source-site (string-ascii 64)) (target-site (string-ascii 64)) (protocol-id (string-ascii 64)))
    (map-get? data-sharing-permissions { source-site: source-site, target-site: target-site, protocol-id: protocol-id })
)

;; Get research data information
(define-read-only (get-research-data (data-id (string-ascii 64)))
    (map-get? research-data { data-id: data-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-research-sites: (var-get total-research-sites),
        total-collaborations: (var-get total-collaborations),
        total-protocols: (var-get total-protocols),
        contract-paused: (var-get contract-paused),
        emergency-mode: (var-get emergency-mode)
    }
)

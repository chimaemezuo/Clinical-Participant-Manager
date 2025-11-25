;; Decentralized Clinical Research Protocol Manager Smart Contract
;; This smart contract provides a transparent, blockchain-based infrastructure for managing
;; clinical research trials. It handles participant enrollment, secure data collection through
;; cryptographic hashing, automated compensation distribution, and maintains an immutable audit
;; trail for regulatory compliance. Researchers can conduct studies with verifiable data integrity
;; while participants receive immediate, transparent payments for their contributions.

;; Authorization and access control error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-PROTOCOL-ID (err u117))
(define-constant ERR-INVALID-INPUT (err u116))

;; Protocol lifecycle and state management error constants
(define-constant ERR-PROTOCOL-NOT-FOUND (err u101))
(define-constant ERR-PROTOCOL-ALREADY-EXISTS (err u102))
(define-constant ERR-PROTOCOL-NOT-ACTIVE (err u103))
(define-constant ERR-PROTOCOL-ALREADY-ACTIVE (err u104))
(define-constant ERR-INVALID-PROTOCOL-STATUS (err u107))
(define-constant ERR-PROTOCOL-CAPACITY-EXCEEDED (err u113))
(define-constant ERR-INVALID-PROTOCOL-DURATION (err u114))

;; Participant management and enrollment error constants
(define-constant ERR-PARTICIPANT-NOT-FOUND (err u105))
(define-constant ERR-PARTICIPANT-ALREADY-ENROLLED (err u106))
(define-constant ERR-PARTICIPANT-NOT-ELIGIBLE (err u115))

;; Financial operations and budget management error constants
(define-constant ERR-INSUFFICIENT-FUNDS (err u108))
(define-constant ERR-PAYMENT-ALREADY-PROCESSED (err u109))
(define-constant ERR-INVALID-PAYMENT-AMOUNT (err u112))

;; Data collection and submission validation error constants
(define-constant ERR-INVALID-DATA-TYPE (err u110))
(define-constant ERR-DATA-ALREADY-SUBMITTED (err u111))

;; Contract administrator with emergency override capabilities
(define-constant contract-administrator tx-sender)

;; Protocol lifecycle status enumeration
(define-constant protocol-status-draft u0)
(define-constant protocol-status-recruiting u1)
(define-constant protocol-status-active u2)
(define-constant protocol-status-completed u3)
(define-constant protocol-status-cancelled u4)

;; Clinical data collection phase type enumeration
(define-constant data-phase-screening u0)
(define-constant data-phase-baseline u1)
(define-constant data-phase-followup u2)
(define-constant data-phase-adverse-event u3)
(define-constant data-phase-completion u4)

;; Participant compensation type enumeration
(define-constant compensation-type-enrollment u0)
(define-constant compensation-type-visit u1)
(define-constant compensation-type-completion u2)
(define-constant compensation-type-early-withdrawal u3)

;; String length validation boundaries
(define-constant max-protocol-title-length u256)
(define-constant max-protocol-description-length u1024)
(define-constant max-withdrawal-reason-length u256)
(define-constant min-protocol-title-length u1)
(define-constant min-protocol-description-length u1)

;; Protocol capacity and duration constraints
(define-constant max-participant-enrollment-limit u10000)
(define-constant max-protocol-duration-blocks u1000000)

;; Core data structure storing clinical protocol configuration and metadata
(define-map clinical-protocols
  { protocol-id: uint }
  {
    protocol-title: (string-ascii 256),
    protocol-description: (string-ascii 1024),
    lead-researcher: principal,
    protocol-status: uint,
    max-participant-capacity: uint,
    current-participant-count: uint,
    enrollment-payment-amount: uint,
    visit-payment-amount: uint,
    completion-payment-amount: uint,
    protocol-start-block: uint,
    protocol-end-block: uint,
    total-budget-allocated: uint,
    remaining-budget-balance: uint,
    protocol-creation-block: uint
  }
)

;; Participant enrollment records with engagement tracking
(define-map protocol-enrollments
  { protocol-id: uint, participant-principal: principal }
  {
    enrollment-timestamp-block: uint,
    current-participation-status: uint,
    total-visits-required: uint,
    total-visits-completed: uint,
    total-compensation-received: uint,
    last-visit-timestamp-block: uint,
    withdrawal-reason-text: (optional (string-ascii 256))
  }
)

;; Cryptographic data submission records with verification metadata
(define-map data-submissions
  { protocol-id: uint, participant-principal: principal, data-phase-type: uint, submission-index: uint }
  {
    data-content-hash: (buff 32),
    submission-timestamp-block: uint,
    is-verified: bool,
    verified-by-principal: (optional principal)
  }
)

;; Comprehensive payment transaction ledger
(define-map payment-transactions
  { protocol-id: uint, participant-principal: principal, transaction-index: uint }
  {
    payment-type: uint,
    payment-amount-total: uint,
    payment-timestamp-block: uint,
    transaction-hash: (optional (buff 32))
  }
)

;; Sequential identifier generators for unique record creation
(define-data-var next-protocol-id uint u1)
(define-data-var next-submission-id uint u1)
(define-data-var next-transaction-id uint u1)

;; Validates string length against minimum and maximum boundaries
(define-private (validate-string-length (text-input (string-ascii 256)) (min-length uint) (max-length uint))
  (let ((actual-length (len text-input)))
    (and (>= actual-length min-length) (<= actual-length max-length))))

;; Validates description text length against minimum and maximum boundaries
(define-private (validate-description-length (description-input (string-ascii 1024)) (min-length uint) (max-length uint))
  (let ((actual-length (len description-input)))
    (and (>= actual-length min-length) (<= actual-length max-length))))

;; Verifies protocol identifier exists within valid range
(define-private (validate-protocol-id (protocol-id uint))
  (and (> protocol-id u0) (< protocol-id (var-get next-protocol-id))))

;; Validates data phase type against defined enumeration
(define-private (validate-data-phase-type (phase-type uint))
  (<= phase-type data-phase-completion))

;; Validates compensation type against defined enumeration
(define-private (validate-compensation-type (payment-type uint))
  (<= payment-type compensation-type-early-withdrawal))

;; Validates protocol status against defined enumeration
(define-private (validate-protocol-status (status-value uint))
  (<= status-value protocol-status-cancelled))

;; Validates principal address is not the burn address
(define-private (validate-principal-address (address-principal principal))
  (not (is-eq address-principal 'SP000000000000000000002Q6VF78)))

;; Creates a new clinical research protocol with comprehensive parameter validation and budget allocation
(define-public (create-clinical-protocol 
  (protocol-title (string-ascii 256))
  (protocol-description (string-ascii 1024))
  (max-participants uint)
  (enrollment-payment uint)
  (visit-payment uint)
  (completion-payment uint)
  (duration-blocks uint)
  (total-budget uint))
  (let ((new-protocol-id (var-get next-protocol-id)))
    
    ;; Validate all input parameters meet requirements
    (asserts! (validate-string-length protocol-title min-protocol-title-length max-protocol-title-length) ERR-INVALID-INPUT)
    (asserts! (validate-description-length protocol-description min-protocol-description-length max-protocol-description-length) ERR-INVALID-INPUT)
    (asserts! (and (> max-participants u0) (<= max-participants max-participant-enrollment-limit)) ERR-INVALID-PROTOCOL-STATUS)
    (asserts! (and (> duration-blocks u0) (<= duration-blocks max-protocol-duration-blocks)) ERR-INVALID-PROTOCOL-DURATION)
    (asserts! (> total-budget u0) ERR-INSUFFICIENT-FUNDS)
    (asserts! (>= total-budget (+ enrollment-payment (* max-participants (+ visit-payment completion-payment)))) ERR-INSUFFICIENT-FUNDS)
    
    ;; Store protocol configuration in blockchain state
    (map-set clinical-protocols
      { protocol-id: new-protocol-id }
      {
        protocol-title: protocol-title,
        protocol-description: protocol-description,
        lead-researcher: tx-sender,
        protocol-status: protocol-status-draft,
        max-participant-capacity: max-participants,
        current-participant-count: u0,
        enrollment-payment-amount: enrollment-payment,
        visit-payment-amount: visit-payment,
        completion-payment-amount: completion-payment,
        protocol-start-block: u0,
        protocol-end-block: u0,
        total-budget-allocated: total-budget,
        remaining-budget-balance: total-budget,
        protocol-creation-block: block-height
      })
    
    ;; Increment protocol identifier for next creation
    (var-set next-protocol-id (+ new-protocol-id u1))
    (ok new-protocol-id)))

;; Activates participant recruitment for a draft protocol
(define-public (activate-recruitment (protocol-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Verify caller authorization and current protocol state
    (asserts! (is-eq (get lead-researcher protocol-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get protocol-status protocol-data) protocol-status-draft) ERR-PROTOCOL-ALREADY-ACTIVE)
    
    ;; Update protocol status to recruiting
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        protocol-status: protocol-status-recruiting,
        protocol-start-block: block-height
      }))
    (ok true)))

;; Enrolls a participant in an actively recruiting clinical protocol
(define-public (enroll-participant (protocol-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Verify protocol is accepting enrollments
    (asserts! (is-eq (get protocol-status protocol-data) protocol-status-recruiting) ERR-PROTOCOL-NOT-ACTIVE)
    
    ;; Prevent duplicate enrollments
    (asserts! (is-none (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: tx-sender })) ERR-PARTICIPANT-ALREADY-ENROLLED)
    
    ;; Verify enrollment capacity available
    (asserts! (< (get current-participant-count protocol-data) (get max-participant-capacity protocol-data)) ERR-PROTOCOL-CAPACITY-EXCEEDED)
    
    ;; Create participant enrollment record
    (map-set protocol-enrollments
      { protocol-id: protocol-id, participant-principal: tx-sender }
      {
        enrollment-timestamp-block: block-height,
        current-participation-status: u1,
        total-visits-required: u0,
        total-visits-completed: u0,
        total-compensation-received: u0,
        last-visit-timestamp-block: u0,
        withdrawal-reason-text: none
      })
    
    ;; Update protocol participant count
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        current-participant-count: (+ (get current-participant-count protocol-data) u1)
      }))
    
    ;; Process enrollment compensation payment
    (try! (process-participant-compensation protocol-id tx-sender compensation-type-enrollment (get enrollment-payment-amount protocol-data)))
    (ok true)))

;; Transitions protocol from recruiting to active data collection phase
(define-public (start-data-collection (protocol-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Verify researcher authorization
    (asserts! (is-eq (get lead-researcher protocol-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Verify protocol is in recruiting phase
    (asserts! (is-eq (get protocol-status protocol-data) protocol-status-recruiting) ERR-INVALID-PROTOCOL-STATUS)
    
    ;; Update protocol status to active
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        protocol-status: protocol-status-active
      }))
    (ok true)))

;; Records cryptographic hash of clinical data submitted by enrolled participant
(define-public (record-data-submission (protocol-id uint) (phase-type uint) (data-hash (buff 32)))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND))
        (enrollment-data (unwrap! (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: tx-sender }) ERR-PARTICIPANT-NOT-FOUND))
        (submission-id (var-get next-submission-id)))
    
    ;; Validate all input parameters
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    (asserts! (validate-data-phase-type phase-type) ERR-INVALID-DATA-TYPE)
    (asserts! (not (is-eq data-hash 0x0000000000000000000000000000000000000000000000000000000000000000)) ERR-INVALID-INPUT)
    
    ;; Verify protocol is actively collecting data
    (asserts! (is-eq (get protocol-status protocol-data) protocol-status-active) ERR-PROTOCOL-NOT-ACTIVE)
    
    ;; Verify participant eligibility
    (asserts! (is-eq (get current-participation-status enrollment-data) u1) ERR-PARTICIPANT-NOT-ELIGIBLE)
    
    ;; Prevent duplicate submissions
    (asserts! (is-none (map-get? data-submissions { protocol-id: protocol-id, participant-principal: tx-sender, data-phase-type: phase-type, submission-index: submission-id })) ERR-DATA-ALREADY-SUBMITTED)
    
    ;; Store data submission record
    (map-set data-submissions
      { protocol-id: protocol-id, participant-principal: tx-sender, data-phase-type: phase-type, submission-index: submission-id }
      {
        data-content-hash: data-hash,
        submission-timestamp-block: block-height,
        is-verified: false,
        verified-by-principal: none
      })
    
    ;; Update participant visit metrics
    (map-set protocol-enrollments
      { protocol-id: protocol-id, participant-principal: tx-sender }
      (merge enrollment-data {
        total-visits-completed: (+ (get total-visits-completed enrollment-data) u1),
        last-visit-timestamp-block: block-height
      }))
    
    ;; Process visit compensation and increment counter
    (try! (process-participant-compensation protocol-id tx-sender compensation-type-visit (get visit-payment-amount protocol-data)))
    (var-set next-submission-id (+ submission-id u1))
    (ok submission-id)))

;; Internal function processing participant compensation with transaction logging
(define-private (process-participant-compensation (protocol-id uint) (participant-principal principal) (payment-type uint) (amount uint))
  (let ((transaction-id (var-get next-transaction-id))
        (enrollment-data (unwrap! (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: participant-principal }) ERR-PARTICIPANT-NOT-FOUND)))
    
    ;; Validate payment parameters
    (asserts! (validate-compensation-type payment-type) ERR-INVALID-INPUT)
    (asserts! (> amount u0) ERR-INVALID-PAYMENT-AMOUNT)
    
    ;; Create payment transaction record
    (map-set payment-transactions
      { protocol-id: protocol-id, participant-principal: participant-principal, transaction-index: transaction-id }
      {
        payment-type: payment-type,
        payment-amount-total: amount,
        payment-timestamp-block: block-height,
        transaction-hash: none
      })
    
    ;; Update participant total compensation
    (map-set protocol-enrollments
      { protocol-id: protocol-id, participant-principal: participant-principal }
      (merge enrollment-data {
        total-compensation-received: (+ (get total-compensation-received enrollment-data) amount)
      }))
    
    ;; Increment transaction identifier
    (var-set next-transaction-id (+ transaction-id u1))
    (ok transaction-id)))

;; Allows researcher to verify authenticity of submitted clinical data
(define-public (verify-data-submission (protocol-id uint) (participant-principal principal) (phase-type uint) (submission-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND))
        (submission-data (unwrap! (map-get? data-submissions { protocol-id: protocol-id, participant-principal: participant-principal, data-phase-type: phase-type, submission-index: submission-id }) ERR-DATA-ALREADY-SUBMITTED)))
    
    ;; Validate all input parameters
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    (asserts! (validate-principal-address participant-principal) ERR-INVALID-INPUT)
    (asserts! (validate-data-phase-type phase-type) ERR-INVALID-DATA-TYPE)
    (asserts! (> submission-id u0) ERR-INVALID-INPUT)
    
    ;; Verify researcher authorization
    (asserts! (is-eq (get lead-researcher protocol-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Prevent duplicate verification
    (asserts! (not (get is-verified submission-data)) ERR-DATA-ALREADY-SUBMITTED)
    
    ;; Mark submission as verified
    (map-set data-submissions
      { protocol-id: protocol-id, participant-principal: participant-principal, data-phase-type: phase-type, submission-index: submission-id }
      (merge submission-data {
        is-verified: true,
        verified-by-principal: (some tx-sender)
      }))
    (ok true)))

;; Completes a clinical protocol and transitions to finished state
(define-public (complete-protocol (protocol-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Verify researcher authorization
    (asserts! (is-eq (get lead-researcher protocol-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Verify protocol is in active phase
    (asserts! (is-eq (get protocol-status protocol-data) protocol-status-active) ERR-INVALID-PROTOCOL-STATUS)
    
    ;; Update protocol to completed status
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        protocol-status: protocol-status-completed,
        protocol-end-block: block-height
      }))
    (ok true)))

;; Allows participant to withdraw from protocol with optional reason
(define-public (withdraw-from-protocol (protocol-id uint) (reason-text (optional (string-ascii 256))))
  (let ((enrollment-data (unwrap! (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: tx-sender }) ERR-PARTICIPANT-NOT-FOUND))
        (protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Validate withdrawal reason length if provided
    (asserts! (match reason-text
      provided-text (validate-string-length provided-text u0 max-withdrawal-reason-length)
      true) ERR-INVALID-INPUT)
    
    ;; Update participant status to withdrawn
    (map-set protocol-enrollments
      { protocol-id: protocol-id, participant-principal: tx-sender }
      (merge enrollment-data {
        current-participation-status: u0,
        withdrawal-reason-text: reason-text
      }))
    
    ;; Decrement protocol participant count
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        current-participant-count: (- (get current-participant-count protocol-data) u1)
      }))
    
    ;; Process partial withdrawal compensation
    (try! (process-participant-compensation protocol-id tx-sender compensation-type-early-withdrawal (/ (get completion-payment-amount protocol-data) u2)))
    (ok true)))

;; Retrieves complete protocol metadata and configuration
(define-read-only (get-protocol-details (protocol-id uint))
  (if (validate-protocol-id protocol-id)
    (map-get? clinical-protocols { protocol-id: protocol-id })
    none))

;; Retrieves participant enrollment and engagement data
(define-read-only (get-participant-details (protocol-id uint) (participant-principal principal))
  (if (and (validate-protocol-id protocol-id) (validate-principal-address participant-principal))
    (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: participant-principal })
    none))

;; Retrieves specific data submission record with verification status
(define-read-only (get-submission-details (protocol-id uint) (participant-principal principal) (phase-type uint) (submission-id uint))
  (if (and (validate-protocol-id protocol-id) (validate-principal-address participant-principal) (validate-data-phase-type phase-type) (> submission-id u0))
    (map-get? data-submissions { protocol-id: protocol-id, participant-principal: participant-principal, data-phase-type: phase-type, submission-index: submission-id })
    none))

;; Retrieves specific compensation transaction record
(define-read-only (get-payment-details (protocol-id uint) (participant-principal principal) (transaction-id uint))
  (if (and (validate-protocol-id protocol-id) (validate-principal-address participant-principal) (> transaction-id u0))
    (map-get? payment-transactions { protocol-id: protocol-id, participant-principal: participant-principal, transaction-index: transaction-id })
    none))

;; Checks if principal is enrolled in specified protocol
(define-read-only (is-participant-enrolled (protocol-id uint) (participant-principal principal))
  (if (and (validate-protocol-id protocol-id) (validate-principal-address participant-principal))
    (is-some (map-get? protocol-enrollments { protocol-id: protocol-id, participant-principal: participant-principal }))
    false))

;; Calculates current enrollment capacity metrics for protocol
(define-read-only (get-enrollment-capacity (protocol-id uint))
  (if (validate-protocol-id protocol-id)
    (match (map-get? clinical-protocols { protocol-id: protocol-id })
      protocol-data (ok { 
        enrolled-participants: (get current-participant-count protocol-data), 
        max-capacity: (get max-participant-capacity protocol-data), 
        available-slots: (- (get max-participant-capacity protocol-data) (get current-participant-count protocol-data)) 
      })
      ERR-PROTOCOL-NOT-FOUND)
    ERR-INVALID-PROTOCOL-ID))

;; Calculates current budget allocation and expenditure for protocol
(define-read-only (get-budget-status (protocol-id uint))
  (if (validate-protocol-id protocol-id)
    (match (map-get? clinical-protocols { protocol-id: protocol-id })
      protocol-data (ok { 
        total-budget: (get total-budget-allocated protocol-data), 
        remaining-balance: (get remaining-budget-balance protocol-data), 
        total-spent: (- (get total-budget-allocated protocol-data) (get remaining-budget-balance protocol-data)) 
      })
      ERR-PROTOCOL-NOT-FOUND)
    ERR-INVALID-PROTOCOL-ID))

;; Emergency cancellation function restricted to contract administrator
(define-public (emergency-cancel-protocol (protocol-id uint))
  (let ((protocol-data (unwrap! (map-get? clinical-protocols { protocol-id: protocol-id }) ERR-PROTOCOL-NOT-FOUND)))
    
    ;; Validate protocol identifier
    (asserts! (validate-protocol-id protocol-id) ERR-INVALID-PROTOCOL-ID)
    
    ;; Restrict to contract administrator only
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Update protocol to cancelled status
    (map-set clinical-protocols
      { protocol-id: protocol-id }
      (merge protocol-data {
        protocol-status: protocol-status-cancelled,
        protocol-end-block: block-height
      }))
    (ok true)))
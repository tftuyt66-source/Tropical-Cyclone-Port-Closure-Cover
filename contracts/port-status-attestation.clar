;; Port Status Attestation Contract
;; Validates official port closure declarations and harbor conditions
;; Tracks closure events, berth status, and port authority bulletins

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized-attestor (err u201))
(define-constant err-invalid-port (err u202))
(define-constant err-port-not-found (err u203))
(define-constant err-closure-not-found (err u204))
(define-constant err-invalid-timestamp (err u205))
(define-constant err-berth-not-found (err u206))
(define-constant err-already-closed (err u207))
(define-constant err-invalid-condition (err u208))

;; Harbor condition levels (US Coast Guard HURCON system)
(define-constant condition-normal "NORMAL")
(define-constant condition-whiskey "WHISKEY") ;; 72 hours
(define-constant condition-xray "XRAY")       ;; 48 hours
(define-constant condition-yankee "YANKEE")   ;; 24 hours
(define-constant condition-zulu "ZULU")       ;; Port closed

;; Data variables
(define-data-var total-ports uint u0)
(define-data-var total-closures uint u0)
(define-data-var total-berths uint u0)

;; Data maps
(define-map authorized-attestors
  { attestor: principal }
  {
    is-authorized: bool,
    port-id: (string-ascii 32),
    authority-name: (string-ascii 64),
    added-at: uint
  }
)

(define-map port-registry
  { port-id: (string-ascii 32) }
  {
    name: (string-ascii 64),
    location: (string-ascii 64),
    country: (string-ascii 32),
    latitude: int,
    longitude: int,
    registered-at: uint
  }
)

(define-map port-status
  { port-id: (string-ascii 32) }
  {
    current-condition: (string-ascii 32),
    is-closed: bool,
    last-updated: uint,
    closure-start: uint,
    closure-reason: (string-ascii 128)
  }
)

(define-map closure-events
  { port-id: (string-ascii 32), event-id: uint }
  {
    condition-level: (string-ascii 32),
    closure-timestamp: uint,
    reopening-timestamp: uint,
    bulletin-reference: (string-ascii 128),
    cyclone-id: (string-ascii 32),
    attestor: principal
  }
)

(define-map berth-registry
  { port-id: (string-ascii 32), berth-id: (string-ascii 32) }
  {
    berth-name: (string-ascii 64),
    capacity: uint,
    berth-type: (string-ascii 32),
    operational: bool
  }
)

(define-map berth-downtime
  { port-id: (string-ascii 32), berth-id: (string-ascii 32), event-id: uint }
  {
    downtime-start: uint,
    downtime-end: uint,
    reason: (string-ascii 128),
    verified: bool
  }
)

(define-map port-bulletins
  { bulletin-id: (string-ascii 64) }
  {
    port-id: (string-ascii 32),
    issue-date: uint,
    message: (string-ascii 256),
    issuer: principal
  }
)

;; Private functions
(define-private (is-authorized-attestor (attestor principal))
  (match (map-get? authorized-attestors { attestor: attestor })
    attestor-data (get is-authorized attestor-data)
    false
  )
)

(define-private (validate-condition-level (condition (string-ascii 32)))
  (or
    (is-eq condition condition-normal)
    (is-eq condition condition-whiskey)
    (is-eq condition condition-xray)
    (is-eq condition condition-yankee)
    (is-eq condition condition-zulu)
  )
)

(define-private (is-closure-condition (condition (string-ascii 32)))
  (is-eq condition condition-zulu)
)

;; Public functions
(define-public (authorize-attestor 
    (attestor principal) 
    (port-id (string-ascii 32))
    (authority-name (string-ascii 64)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-attestors
      { attestor: attestor }
      {
        is-authorized: true,
        port-id: port-id,
        authority-name: authority-name,
        added-at: burn-block-height
      }
    ))
  )
)

(define-public (revoke-attestor (attestor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-attestors
      { attestor: attestor }
      {
        is-authorized: false,
        port-id: "",
        authority-name: "",
        added-at: u0
      }
    ))
  )
)

(define-public (register-port
    (port-id (string-ascii 32))
    (name (string-ascii 64))
    (location (string-ascii 64))
    (country (string-ascii 32))
    (latitude int)
    (longitude int))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set port-registry
      { port-id: port-id }
      {
        name: name,
        location: location,
        country: country,
        latitude: latitude,
        longitude: longitude,
        registered-at: burn-block-height
      }
    )
    
    (map-set port-status
      { port-id: port-id }
      {
        current-condition: condition-normal,
        is-closed: false,
        last-updated: burn-block-height,
        closure-start: u0,
        closure-reason: ""
      }
    )
    
    (var-set total-ports (+ (var-get total-ports) u1))
    (ok true)
  )
)

(define-public (declare-port-condition
    (port-id (string-ascii 32))
    (condition-level (string-ascii 32))
    (bulletin-reference (string-ascii 128))
    (cyclone-id (string-ascii 32)))
  (begin
    (asserts! (is-authorized-attestor tx-sender) err-unauthorized-attestor)
    (asserts! (validate-condition-level condition-level) err-invalid-condition)
    
    (let
      (
        (event-id (var-get total-closures))
        (is-closing (is-closure-condition condition-level))
      )
      
      ;; Update port status
      (map-set port-status
        { port-id: port-id }
        {
          current-condition: condition-level,
          is-closed: is-closing,
          last-updated: burn-block-height,
          closure-start: (if is-closing burn-block-height u0),
          closure-reason: bulletin-reference
        }
      )
      
      ;; Record closure event
      (map-set closure-events
        { port-id: port-id, event-id: event-id }
        {
          condition-level: condition-level,
          closure-timestamp: burn-block-height,
          reopening-timestamp: u0,
          bulletin-reference: bulletin-reference,
          cyclone-id: cyclone-id,
          attestor: tx-sender
        }
      )
      
      (if is-closing
        (var-set total-closures (+ (var-get total-closures) u1))
        true
      )
      
      (ok event-id)
    )
  )
)

(define-public (declare-port-reopening
    (port-id (string-ascii 32))
    (event-id uint)
    (bulletin-reference (string-ascii 128)))
  (begin
    (asserts! (is-authorized-attestor tx-sender) err-unauthorized-attestor)
    
    ;; Update port status to normal
    (match (map-get? port-status { port-id: port-id })
      status-data
        (begin
          (map-set port-status
            { port-id: port-id }
            {
              current-condition: condition-normal,
              is-closed: false,
              last-updated: burn-block-height,
              closure-start: u0,
              closure-reason: ""
            }
          )
          
          ;; Update closure event with reopening timestamp
          (match (map-get? closure-events { port-id: port-id, event-id: event-id })
            event-data
              (begin
                (map-set closure-events
                  { port-id: port-id, event-id: event-id }
                  (merge event-data { reopening-timestamp: burn-block-height })
                )
                (ok true)
              )
            err-closure-not-found
          )
        )
      err-port-not-found
    )
  )
)

(define-public (register-berth
    (port-id (string-ascii 32))
    (berth-id (string-ascii 32))
    (berth-name (string-ascii 64))
    (capacity uint)
    (berth-type (string-ascii 32)))
  (begin
    (asserts! (is-authorized-attestor tx-sender) err-unauthorized-attestor)
    
    (map-set berth-registry
      { port-id: port-id, berth-id: berth-id }
      {
        berth-name: berth-name,
        capacity: capacity,
        berth-type: berth-type,
        operational: true
      }
    )
    
    (var-set total-berths (+ (var-get total-berths) u1))
    (ok true)
  )
)

(define-public (record-berth-downtime
    (port-id (string-ascii 32))
    (berth-id (string-ascii 32))
    (event-id uint)
    (downtime-start uint)
    (downtime-end uint)
    (reason (string-ascii 128)))
  (begin
    (asserts! (is-authorized-attestor tx-sender) err-unauthorized-attestor)
    (asserts! (< downtime-start downtime-end) err-invalid-timestamp)
    
    (map-set berth-downtime
      { port-id: port-id, berth-id: berth-id, event-id: event-id }
      {
        downtime-start: downtime-start,
        downtime-end: downtime-end,
        reason: reason,
        verified: true
      }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-port-info (port-id (string-ascii 32)))
  (map-get? port-registry { port-id: port-id })
)

(define-read-only (get-port-status (port-id (string-ascii 32)))
  (map-get? port-status { port-id: port-id })
)

(define-read-only (get-closure-event (port-id (string-ascii 32)) (event-id uint))
  (map-get? closure-events { port-id: port-id, event-id: event-id })
)

(define-read-only (get-berth-info (port-id (string-ascii 32)) (berth-id (string-ascii 32)))
  (map-get? berth-registry { port-id: port-id, berth-id: berth-id })
)

(define-read-only (get-berth-downtime 
    (port-id (string-ascii 32)) 
    (berth-id (string-ascii 32)) 
    (event-id uint))
  (map-get? berth-downtime { port-id: port-id, berth-id: berth-id, event-id: event-id })
)

(define-read-only (is-port-closed (port-id (string-ascii 32)))
  (match (map-get? port-status { port-id: port-id })
    status-data (get is-closed status-data)
    false
  )
)

(define-read-only (get-attestor-info (attestor principal))
  (map-get? authorized-attestors { attestor: attestor })
)

(define-read-only (get-contract-stats)
  {
    owner: contract-owner,
    total-ports: (var-get total-ports),
    total-closures: (var-get total-closures),
    total-berths: (var-get total-berths)
  }
)

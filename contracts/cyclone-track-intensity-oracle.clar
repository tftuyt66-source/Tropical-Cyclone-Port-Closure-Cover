;; Cyclone Track Intensity Oracle
;; Provides real-time cyclone tracking and intensity data for parametric insurance
;; Records cyclone positions, wind speeds, radii, and historical best track data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-cyclone (err u101))
(define-constant err-invalid-coordinates (err u102))
(define-constant err-invalid-wind-speed (err u103))
(define-constant err-cyclone-not-found (err u104))
(define-constant err-unauthorized-oracle (err u105))

;; Maximum values for validation
(define-constant max-wind-speed u300) ;; 300 knots maximum
(define-constant max-latitude u9000)  ;; 90.00 degrees
(define-constant max-longitude u18000) ;; 180.00 degrees
(define-constant max-radius u500)     ;; 500 nautical miles maximum

;; Data variables
(define-data-var contract-active bool true)
(define-data-var oracle-count uint u0)

;; Data maps
(define-map cyclone-positions
  { cyclone-id: (string-ascii 32) }
  {
    latitude: int,
    longitude: int,
    timestamp: uint,
    last-updated: uint,
    is-active: bool
  }
)

(define-map cyclone-intensity
  { cyclone-id: (string-ascii 32) }
  {
    max-sustained-winds: uint,
    wind-radii-34kt: uint,
    wind-radii-50kt: uint,
    wind-radii-64kt: uint,
    category: uint,
    pressure: uint
  }
)

(define-map cyclone-metadata
  { cyclone-id: (string-ascii 32) }
  {
    name: (string-ascii 64),
    basin: (string-ascii 16),
    season: uint,
    formation-date: uint,
    status: (string-ascii 32)
  }
)

(define-map authorized-oracles
  { oracle: principal }
  {
    is-authorized: bool,
    oracle-type: (string-ascii 32),
    added-at: uint
  }
)

(define-map cyclone-history
  { cyclone-id: (string-ascii 32), sequence: uint }
  {
    latitude: int,
    longitude: int,
    wind-speed: uint,
    timestamp: uint,
    advisory-number: uint
  }
)

;; Private functions
(define-private (is-authorized-oracle (oracle principal))
  (match (map-get? authorized-oracles { oracle: oracle })
    oracle-data (get is-authorized oracle-data)
    false
  )
)

(define-private (validate-coordinates (lat int) (lon int))
  (and
    (<= (if (< lat 0) (* lat -1) lat) (to-int max-latitude))
    (<= (if (< lon 0) (* lon -1) lon) (to-int max-longitude))
  )
)

(define-private (validate-wind-speed (speed uint))
  (and (> speed u0) (<= speed max-wind-speed))
)

(define-private (calculate-category (wind-speed uint))
  (if (<= wind-speed u33)
      u0 ;; Tropical Depression
      (if (<= wind-speed u63)
          u1 ;; Tropical Storm
          (if (<= wind-speed u82)
              u2 ;; Category 1 Hurricane
              (if (<= wind-speed u95)
                  u3 ;; Category 2 Hurricane
                  (if (<= wind-speed u112)
                      u4 ;; Category 3 Hurricane
                      (if (<= wind-speed u136)
                          u5 ;; Category 4 Hurricane
                          u6 ;; Category 5 Hurricane
                      )
                  )
              )
          )
      )
  )
)

;; Public functions
(define-public (authorize-oracle (oracle principal) (oracle-type (string-ascii 32)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles
      { oracle: oracle }
      {
        is-authorized: true,
        oracle-type: oracle-type,
        added-at: burn-block-height
      }
    ))
  )
)

(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles
      { oracle: oracle }
      {
        is-authorized: false,
        oracle-type: "",
        added-at: u0
      }
    ))
  )
)

(define-public (update-cyclone-position 
    (cyclone-id (string-ascii 32))
    (latitude int)
    (longitude int)
    (wind-speed uint)
    (wind-radius-64 uint))
  (begin
    (asserts! (var-get contract-active) err-invalid-cyclone)
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized-oracle)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (validate-wind-speed wind-speed) err-invalid-wind-speed)
    
    ;; Update position
    (map-set cyclone-positions
      { cyclone-id: cyclone-id }
      {
        latitude: latitude,
        longitude: longitude,
        timestamp: burn-block-height,
        last-updated: burn-block-height,
        is-active: true
      }
    )
    
    ;; Update intensity
    (map-set cyclone-intensity
      { cyclone-id: cyclone-id }
      {
        max-sustained-winds: wind-speed,
        wind-radii-34kt: (if (>= wind-speed u34) wind-radius-64 u0),
        wind-radii-50kt: (if (>= wind-speed u50) wind-radius-64 u0),
        wind-radii-64kt: wind-radius-64,
        category: (calculate-category wind-speed),
        pressure: u1013 ;; Default pressure
      }
    )
    
    (ok true)
  )
)

(define-public (create-cyclone
    (cyclone-id (string-ascii 32))
    (name (string-ascii 64))
    (basin (string-ascii 16))
    (season uint))
  (begin
    (asserts! (var-get contract-active) err-invalid-cyclone)
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized-oracle)
    
    (map-set cyclone-metadata
      { cyclone-id: cyclone-id }
      {
        name: name,
        basin: basin,
        season: season,
        formation-date: burn-block-height,
        status: "ACTIVE"
      }
    )
    
    (var-set oracle-count (+ (var-get oracle-count) u1))
    (ok true)
  )
)

(define-public (add-historical-track
    (cyclone-id (string-ascii 32))
    (sequence uint)
    (latitude int)
    (longitude int)
    (wind-speed uint)
    (advisory-number uint))
  (begin
    (asserts! (var-get contract-active) err-invalid-cyclone)
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized-oracle)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (validate-wind-speed wind-speed) err-invalid-wind-speed)
    
    (map-set cyclone-history
      { cyclone-id: cyclone-id, sequence: sequence }
      {
        latitude: latitude,
        longitude: longitude,
        wind-speed: wind-speed,
        timestamp: burn-block-height,
        advisory-number: advisory-number
      }
    )
    
    (ok true)
  )
)

(define-public (deactivate-cyclone (cyclone-id (string-ascii 32)))
  (begin
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized-oracle)
    
    (match (map-get? cyclone-positions { cyclone-id: cyclone-id })
      position-data
        (begin
          (map-set cyclone-positions
            { cyclone-id: cyclone-id }
            (merge position-data { is-active: false })
          )
          (match (map-get? cyclone-metadata { cyclone-id: cyclone-id })
            metadata
              (begin
                (map-set cyclone-metadata
                  { cyclone-id: cyclone-id }
                  (merge metadata { status: "INACTIVE" })
                )
                (ok true)
              )
            (ok true)
          )
        )
      err-cyclone-not-found
    )
  )
)

;; Read-only functions
(define-read-only (get-cyclone-position (cyclone-id (string-ascii 32)))
  (map-get? cyclone-positions { cyclone-id: cyclone-id })
)

(define-read-only (get-cyclone-intensity (cyclone-id (string-ascii 32)))
  (map-get? cyclone-intensity { cyclone-id: cyclone-id })
)

(define-read-only (get-cyclone-metadata (cyclone-id (string-ascii 32)))
  (map-get? cyclone-metadata { cyclone-id: cyclone-id })
)

(define-read-only (get-oracle-authorization (oracle principal))
  (map-get? authorized-oracles { oracle: oracle })
)

(define-read-only (get-historical-track (cyclone-id (string-ascii 32)) (sequence uint))
  (map-get? cyclone-history { cyclone-id: cyclone-id, sequence: sequence })
)

(define-read-only (get-contract-info)
  {
    owner: contract-owner,
    active: (var-get contract-active),
    total-cyclones: (var-get oracle-count)
  }
)

(define-read-only (is-cyclone-active (cyclone-id (string-ascii 32)))
  (match (map-get? cyclone-positions { cyclone-id: cyclone-id })
    position-data (get is-active position-data)
    false
  )
)

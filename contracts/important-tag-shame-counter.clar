;; important-tag-shame-counter.clar
;; Counts how many !important flags you added in desperate 3am debugging rage
;; A blockchain-based confession booth for CSS sins

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-shame-overflow (err u204))

;; Shame level thresholds
(define-constant SHAME-LEVEL-INNOCENT u0)
(define-constant SHAME-LEVEL-ROOKIE u5)
(define-constant SHAME-LEVEL-INTERMEDIATE u20)
(define-constant SHAME-LEVEL-VETERAN u50)
(define-constant SHAME-LEVEL-MASTER-OF-CHAOS u100)
(define-constant SHAME-LEVEL-CSS-DEMON u200)

;; Time-based classifications
(define-constant HOUR-MIDNIGHT u0)
(define-constant HOUR-3AM u3)
(define-constant HOUR-MORNING u6)
(define-constant HOUR-AFTERNOON u12)
(define-constant HOUR-EVENING u18)

;; Data Variables
(define-data-var global-shame-counter uint u0)
(define-data-var total-debugging-sessions uint u0)
(define-data-var total-developers-in-shame uint u0)
(define-data-var hall-of-shame-threshold uint u100)

;; Data Maps
;; Individual developer shame tracking
(define-map developer-shame
  { developer: principal }
  {
    total-important-count: uint,
    midnight-count: uint,
    three-am-count: uint,
    morning-count: uint,
    afternoon-count: uint,
    evening-count: uint,
    shame-level: uint,
    last-incident: uint,
    consecutive-days: uint,
    peak-shame-day: uint
  }
)

;; Detailed incident logging
(define-map shame-incidents
  { developer: principal, incident-id: uint }
  {
    timestamp: uint,
    hour-of-day: uint,
    important-count: uint,
    desperation-level: uint,
    css-property: (string-ascii 64),
    reason: (string-ascii 256),
    forgiveness-received: bool
  }
)

;; Daily shame statistics
(define-map daily-shame-stats
  { date: uint }
  {
    total-incidents: uint,
    total-important-tags: uint,
    most-desperate-hour: uint,
    active-developers: uint
  }
)

;; Hall of Shame (top offenders)
(define-map hall-of-shame
  { rank: uint }
  {
    developer: principal,
    shame-score: uint,
    title: (string-ascii 64)
  }
)

;; Forgiveness requests
(define-map forgiveness-requests
  { developer: principal, request-id: uint }
  {
    incident-id: uint,
    confession: (string-ascii 512),
    approved: bool,
    approver: (optional principal)
  }
)

;; Shame level titles
(define-map shame-titles
  { level: uint }
  { title: (string-ascii 64) }
)

;; Read-only functions

;; Get global shame counter
(define-read-only (get-global-shame-counter)
  (ok (var-get global-shame-counter))
)

;; Get total debugging sessions
(define-read-only (get-total-debugging-sessions)
  (ok (var-get total-debugging-sessions))
)

;; Get developer shame statistics
(define-read-only (get-developer-shame (developer principal))
  (ok (map-get? developer-shame { developer: developer }))
)

;; Get specific incident details
(define-read-only (get-shame-incident (developer principal) (incident-id uint))
  (ok (map-get? shame-incidents { developer: developer, incident-id: incident-id }))
)

;; Get daily statistics
(define-read-only (get-daily-stats (date uint))
  (ok (map-get? daily-shame-stats { date: date }))
)

;; Get hall of shame entry
(define-read-only (get-hall-of-shame-entry (rank uint))
  (ok (map-get? hall-of-shame { rank: rank }))
)

;; Calculate shame level based on count
(define-read-only (calculate-shame-level (important-count uint))
  (if (< important-count SHAME-LEVEL-ROOKIE)
    (ok SHAME-LEVEL-INNOCENT)
    (if (< important-count SHAME-LEVEL-INTERMEDIATE)
      (ok SHAME-LEVEL-ROOKIE)
      (if (< important-count SHAME-LEVEL-VETERAN)
        (ok SHAME-LEVEL-INTERMEDIATE)
        (if (< important-count SHAME-LEVEL-MASTER-OF-CHAOS)
          (ok SHAME-LEVEL-VETERAN)
          (if (< important-count SHAME-LEVEL-CSS-DEMON)
            (ok SHAME-LEVEL-MASTER-OF-CHAOS)
            (ok SHAME-LEVEL-CSS-DEMON)
          )
        )
      )
    )
  )
)

;; Get shame title for a developer
(define-read-only (get-shame-title (developer principal))
  (let
    (
      (shame-data (unwrap! (map-get? developer-shame { developer: developer }) err-not-found))
      (level (get shame-level shame-data))
    )
    (ok (map-get? shame-titles { level: level }))
  )
)

;; Check if it's peak shame hours (midnight to 4am)
(define-read-only (is-peak-shame-hours (hour uint))
  (ok (or (<= hour u4) (>= hour u23)))
)

;; Calculate desperation multiplier based on time
(define-read-only (calculate-desperation-multiplier (hour uint))
  (if (<= hour u4)
    (ok u3)
    (if (<= hour u6)
      (ok u2)
      (ok u1)
    )
  )
)

;; Public functions

;; Log an !important incident
(define-public (log-important-incident
  (hour-of-day uint)
  (important-count uint)
  (desperation-level uint)
  (css-property (string-ascii 64))
  (reason (string-ascii 256))
)
  (let
    (
      (developer tx-sender)
      (current-time stacks-block-height)
      (current-date (/ current-time u144))
      (current-shame (default-to
        {
          total-important-count: u0,
          midnight-count: u0,
          three-am-count: u0,
          morning-count: u0,
          afternoon-count: u0,
          evening-count: u0,
          shame-level: SHAME-LEVEL-INNOCENT,
          last-incident: u0,
          consecutive-days: u0,
          peak-shame-day: u0
        }
        (map-get? developer-shame { developer: developer })
      ))
      (incident-id (+ (get total-important-count current-shame) u1))
      (daily-stats (default-to
        {
          total-incidents: u0,
          total-important-tags: u0,
          most-desperate-hour: u0,
          active-developers: u0
        }
        (map-get? daily-shame-stats { date: current-date })
      ))
    )
    ;; Validate inputs
    (asserts! (< hour-of-day u24) err-invalid-input)
    (asserts! (> important-count u0) err-invalid-input)
    (asserts! (<= desperation-level u10) err-invalid-input)
    
    ;; Log the incident
    (map-set shame-incidents
      { developer: developer, incident-id: incident-id }
      {
        timestamp: current-time,
        hour-of-day: hour-of-day,
        important-count: important-count,
        desperation-level: desperation-level,
        css-property: css-property,
        reason: reason,
        forgiveness-received: false
      }
    )
    
    ;; Update developer shame statistics
    (let
      (
        (new-total (+ (get total-important-count current-shame) important-count))
        (new-shame-level (unwrap! (calculate-shame-level new-total) err-invalid-input))
      )
      (map-set developer-shame
        { developer: developer }
        {
          total-important-count: new-total,
          midnight-count: (if (<= hour-of-day HOUR-MIDNIGHT)
            (+ (get midnight-count current-shame) important-count)
            (get midnight-count current-shame)
          ),
          three-am-count: (if (is-eq hour-of-day HOUR-3AM)
            (+ (get three-am-count current-shame) important-count)
            (get three-am-count current-shame)
          ),
          morning-count: (if (and (>= hour-of-day HOUR-MORNING) (< hour-of-day HOUR-AFTERNOON))
            (+ (get morning-count current-shame) important-count)
            (get morning-count current-shame)
          ),
          afternoon-count: (if (and (>= hour-of-day HOUR-AFTERNOON) (< hour-of-day HOUR-EVENING))
            (+ (get afternoon-count current-shame) important-count)
            (get afternoon-count current-shame)
          ),
          evening-count: (if (>= hour-of-day HOUR-EVENING)
            (+ (get evening-count current-shame) important-count)
            (get evening-count current-shame)
          ),
          shame-level: new-shame-level,
          last-incident: current-time,
          consecutive-days: (if (is-eq (get last-incident current-shame) (- current-date u1))
            (+ (get consecutive-days current-shame) u1)
            u1
          ),
          peak-shame-day: (if (> important-count (get peak-shame-day current-shame))
            important-count
            (get peak-shame-day current-shame)
          )
        }
      )
    )
    
    ;; Update daily statistics
    (map-set daily-shame-stats
      { date: current-date }
      {
        total-incidents: (+ (get total-incidents daily-stats) u1),
        total-important-tags: (+ (get total-important-tags daily-stats) important-count),
        most-desperate-hour: (if (> desperation-level (get most-desperate-hour daily-stats))
          hour-of-day
          (get most-desperate-hour daily-stats)
        ),
        active-developers: (+ (get active-developers daily-stats) u1)
      }
    )
    
    ;; Update global counters
    (var-set global-shame-counter (+ (var-get global-shame-counter) important-count))
    (var-set total-debugging-sessions (+ (var-get total-debugging-sessions) u1))
    
    (ok incident-id)
  )
)

;; Request forgiveness for a shameful incident
(define-public (request-forgiveness
  (incident-id uint)
  (confession (string-ascii 512))
)
  (let
    (
      (developer tx-sender)
      (incident (unwrap! (map-get? shame-incidents { developer: developer, incident-id: incident-id }) err-not-found))
      (shame-data (unwrap! (map-get? developer-shame { developer: developer }) err-not-found))
      (request-id (+ incident-id u1000))
    )
    ;; Store forgiveness request
    (map-set forgiveness-requests
      { developer: developer, request-id: request-id }
      {
        incident-id: incident-id,
        confession: confession,
        approved: false,
        approver: none
      }
    )
    (ok request-id)
  )
)

;; Grant forgiveness (anyone can forgive, we're all sinners)
(define-public (grant-forgiveness
  (sinner principal)
  (request-id uint)
)
  (let
    (
      (approver tx-sender)
      (request (unwrap! (map-get? forgiveness-requests { developer: sinner, request-id: request-id }) err-not-found))
      (incident-id (get incident-id request))
      (incident (unwrap! (map-get? shame-incidents { developer: sinner, incident-id: incident-id }) err-not-found))
      (shame-data (unwrap! (map-get? developer-shame { developer: sinner }) err-not-found))
    )
    ;; Mark incident as forgiven
    (map-set shame-incidents
      { developer: sinner, incident-id: incident-id }
      (merge incident { forgiveness-received: true })
    )
    
    ;; Update forgiveness request
    (map-set forgiveness-requests
      { developer: sinner, request-id: request-id }
      (merge request { approved: true, approver: (some approver) })
    )
    
    ;; Reduce shame counter by 1 as a token gesture
    (map-set developer-shame
      { developer: sinner }
      (merge shame-data { 
        total-important-count: (if (> (get total-important-count shame-data) u0)
          (- (get total-important-count shame-data) u1)
          u0
        )
      })
    )
    
    (ok true)
  )
)

;; Accept your shame and join the hall of shame
(define-public (embrace-the-shame)
  (let
    (
      (developer tx-sender)
      (shame-data (unwrap! (map-get? developer-shame { developer: developer }) err-not-found))
      (shame-count (get total-important-count shame-data))
    )
    ;; Only true CSS sinners can join (threshold check)
    (asserts! (>= shame-count (var-get hall-of-shame-threshold)) err-shame-overflow)
    
    ;; Add to hall of shame
    (map-set hall-of-shame
      { rank: (var-get total-developers-in-shame) }
      {
        developer: developer,
        shame-score: shame-count,
        title: "CSS Chaos Engineer"
      }
    )
    
    (var-set total-developers-in-shame (+ (var-get total-developers-in-shame) u1))
    (ok true)
  )
)

;; Reset shame counter (requires facing your demons first)
(define-public (reset-shame-counter)
  (let
    (
      (developer tx-sender)
      (shame-data (unwrap! (map-get? developer-shame { developer: developer }) err-not-found))
    )
    ;; Store final count before reset
    (map-set developer-shame
      { developer: developer }
      (merge shame-data {
        total-important-count: u0,
        shame-level: SHAME-LEVEL-INNOCENT,
        consecutive-days: u0
      })
    )
    (ok true)
  )
)

;; title: important-tag-shame-counter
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


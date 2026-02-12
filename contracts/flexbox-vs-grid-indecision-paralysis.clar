;; flexbox-vs-grid-indecision-paralysis.clar
;; Logs time spent reading 'When to use Grid vs Flexbox' articles (still no answer)
;; A therapeutic smart contract for tracking CSS layout decision paralysis

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-time (err u102))
(define-constant err-invalid-decision (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-exists (err u105))

;; Decision types
(define-constant DECISION-FLEXBOX u1)
(define-constant DECISION-GRID u2)
(define-constant DECISION-STILL-UNDECIDED u3)
(define-constant DECISION-GAVE-UP-USED-TABLE u4)

;; Data Variables
(define-data-var total-articles-read uint u0)
(define-data-var total-time-wasted uint u0)
(define-data-var total-sessions uint u0)
(define-data-var paralysis-severity-index uint u0)

;; Data Maps
;; Tracking individual reading sessions
(define-map reading-sessions
  { session-id: uint }
  {
    developer: principal,
    article-url: (string-ascii 256),
    time-spent-minutes: uint,
    decision-made: uint,
    timestamp: uint,
    confidence-level: uint,
    article-count: uint
  }
)

;; Developer statistics
(define-map developer-stats
  { developer: principal }
  {
    total-articles: uint,
    total-time: uint,
    sessions: uint,
    flexbox-decisions: uint,
    grid-decisions: uint,
    undecided-count: uint,
    gave-up-count: uint,
    average-confidence: uint
  }
)

;; Article tracking to see which articles are read most
(define-map article-popularity
  { article-url: (string-ascii 256) }
  {
    read-count: uint,
    total-time-on-article: uint,
    helpful-votes: uint,
    confusion-votes: uint
  }
)

;; Decision history for pattern analysis
(define-map decision-history
  { developer: principal, decision-number: uint }
  {
    decision-type: uint,
    time-to-decide: uint,
    confidence: uint,
    timestamp: uint
  }
)

;; Read-only functions

;; Get total articles read across all developers
(define-read-only (get-total-articles-read)
  (ok (var-get total-articles-read))
)

;; Get total time wasted by all developers
(define-read-only (get-total-time-wasted)
  (ok (var-get total-time-wasted))
)

;; Get paralysis severity index (calculated metric)
(define-read-only (get-paralysis-severity-index)
  (ok (var-get paralysis-severity-index))
)

;; Get reading session details
(define-read-only (get-reading-session (session-id uint))
  (ok (map-get? reading-sessions { session-id: session-id }))
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats { developer: developer }))
)

;; Get article popularity data
(define-read-only (get-article-popularity (article-url (string-ascii 256)))
  (ok (map-get? article-popularity { article-url: article-url }))
)

;; Get decision history for a developer
(define-read-only (get-decision-history (developer principal) (decision-number uint))
  (ok (map-get? decision-history { developer: developer, decision-number: decision-number }))
)

;; Calculate average time per article for a developer
(define-read-only (calculate-average-time (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-stats { developer: developer }) err-not-found))
      (total-time (get total-time stats))
      (total-articles (get total-articles stats))
    )
    (if (> total-articles u0)
      (ok (/ total-time total-articles))
      (ok u0)
    )
  )
)

;; Check if developer is in severe paralysis state
(define-read-only (is-in-severe-paralysis (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-stats { developer: developer }) err-not-found))
      (undecided (get undecided-count stats))
      (total (get sessions stats))
    )
    (if (and (> total u5) (> undecided (/ (* total u7) u10)))
      (ok true)
      (ok false)
    )
  )
)

;; Public functions

;; Log a new reading session
(define-public (log-reading-session 
  (article-url (string-ascii 256))
  (time-spent-minutes uint)
  (decision-made uint)
  (confidence-level uint)
)
  (let
    (
      (session-id (+ (var-get total-sessions) u1))
      (current-time stacks-block-height)
      (developer tx-sender)
      (current-stats (default-to 
        {
          total-articles: u0,
          total-time: u0,
          sessions: u0,
          flexbox-decisions: u0,
          grid-decisions: u0,
          undecided-count: u0,
          gave-up-count: u0,
          average-confidence: u0
        }
        (map-get? developer-stats { developer: developer })
      ))
      (article-stats (default-to
        {
          read-count: u0,
          total-time-on-article: u0,
          helpful-votes: u0,
          confusion-votes: u0
        }
        (map-get? article-popularity { article-url: article-url })
      ))
    )
    ;; Validate inputs
    (asserts! (> time-spent-minutes u0) err-invalid-time)
    (asserts! (<= confidence-level u100) err-invalid-decision)
    (asserts! (<= decision-made DECISION-GAVE-UP-USED-TABLE) err-invalid-decision)
    
    ;; Store session data
    (map-set reading-sessions
      { session-id: session-id }
      {
        developer: developer,
        article-url: article-url,
        time-spent-minutes: time-spent-minutes,
        decision-made: decision-made,
        timestamp: current-time,
        confidence-level: confidence-level,
        article-count: (+ (get total-articles current-stats) u1)
      }
    )
    
    ;; Update developer stats
    (map-set developer-stats
      { developer: developer }
      {
        total-articles: (+ (get total-articles current-stats) u1),
        total-time: (+ (get total-time current-stats) time-spent-minutes),
        sessions: (+ (get sessions current-stats) u1),
        flexbox-decisions: (if (is-eq decision-made DECISION-FLEXBOX)
          (+ (get flexbox-decisions current-stats) u1)
          (get flexbox-decisions current-stats)
        ),
        grid-decisions: (if (is-eq decision-made DECISION-GRID)
          (+ (get grid-decisions current-stats) u1)
          (get grid-decisions current-stats)
        ),
        undecided-count: (if (is-eq decision-made DECISION-STILL-UNDECIDED)
          (+ (get undecided-count current-stats) u1)
          (get undecided-count current-stats)
        ),
        gave-up-count: (if (is-eq decision-made DECISION-GAVE-UP-USED-TABLE)
          (+ (get gave-up-count current-stats) u1)
          (get gave-up-count current-stats)
        ),
        average-confidence: (/ (+ (* (get average-confidence current-stats) (get sessions current-stats)) confidence-level)
                               (+ (get sessions current-stats) u1))
      }
    )
    
    ;; Update article popularity
    (map-set article-popularity
      { article-url: article-url }
      {
        read-count: (+ (get read-count article-stats) u1),
        total-time-on-article: (+ (get total-time-on-article article-stats) time-spent-minutes),
        helpful-votes: (get helpful-votes article-stats),
        confusion-votes: (get confusion-votes article-stats)
      }
    )
    
    ;; Update global counters
    (var-set total-articles-read (+ (var-get total-articles-read) u1))
    (var-set total-time-wasted (+ (var-get total-time-wasted) time-spent-minutes))
    (var-set total-sessions session-id)
    
    ;; Calculate and update paralysis severity index
    (var-set paralysis-severity-index 
      (/ (* (var-get total-time-wasted) u100) 
         (+ (var-get total-sessions) u1))
    )
    
    (ok session-id)
  )
)

;; Vote on article helpfulness
(define-public (vote-article-helpful (article-url (string-ascii 256)))
  (let
    (
      (article-stats (unwrap! (map-get? article-popularity { article-url: article-url }) err-not-found))
    )
    (map-set article-popularity
      { article-url: article-url }
      {
        read-count: (get read-count article-stats),
        total-time-on-article: (get total-time-on-article article-stats),
        helpful-votes: (+ (get helpful-votes article-stats) u1),
        confusion-votes: (get confusion-votes article-stats)
      }
    )
    (ok true)
  )
)

;; Vote on article causing confusion
(define-public (vote-article-confusing (article-url (string-ascii 256)))
  (let
    (
      (article-stats (unwrap! (map-get? article-popularity { article-url: article-url }) err-not-found))
    )
    (map-set article-popularity
      { article-url: article-url }
      {
        read-count: (get read-count article-stats),
        total-time-on-article: (get total-time-on-article article-stats),
        helpful-votes: (get helpful-votes article-stats),
        confusion-votes: (+ (get confusion-votes article-stats) u1)
      }
    )
    (ok true)
  )
)

;; Emergency function: Accept your paralysis and move on
(define-public (accept-paralysis-and-move-on)
  (let
    (
      (developer tx-sender)
      (stats (default-to
        {
          total-articles: u0,
          total-time: u0,
          sessions: u0,
          flexbox-decisions: u0,
          grid-decisions: u0,
          undecided-count: u0,
          gave-up-count: u0,
          average-confidence: u0
        }
        (map-get? developer-stats { developer: developer })
      ))
    )
    ;; Reset paralysis by acknowledging it
    (map-set developer-stats
      { developer: developer }
      {
        total-articles: (get total-articles stats),
        total-time: (get total-time stats),
        sessions: (get sessions stats),
        flexbox-decisions: (get flexbox-decisions stats),
        grid-decisions: (get grid-decisions stats),
        undecided-count: u0,
        gave-up-count: (+ (get gave-up-count stats) u1),
        average-confidence: u50
      }
    )
    (ok true)
  )
)

;; title: flexbox-vs-grid-indecision-paralysis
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


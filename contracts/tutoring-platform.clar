;; Peer-to-Peer Tutoring Platform
;; A decentralized marketplace connecting tutors with students through verified learning sessions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-session-not-booked (err u105))
(define-constant err-session-already-confirmed (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-tutor-not-available (err u109))
(define-constant err-invalid-time (err u110))
(define-constant err-already-confirmed (err u111))
(define-constant err-cannot-cancel (err u112))

;; Session status types
(define-constant status-booked u1)
(define-constant status-tutor-confirmed u2)
(define-constant status-student-confirmed u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)

;; Data Variables
(define-data-var session-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Data Maps

;; Tutor profiles with expertise and rates
(define-map tutors
  principal
  {
    subject-expertise: (string-ascii 100),
    hourly-rate: uint,
    total-sessions: uint,
    total-earnings: uint,
    is-available: bool,
    registration-block: uint,
    bio: (string-ascii 500)
  }
)

;; Session records tracking all tutoring interactions
(define-map sessions
  uint
  {
    tutor: principal,
    student: principal,
    amount: uint,
    status: uint,
    scheduled-time: uint,
    duration-hours: uint,
    subject: (string-ascii 100),
    tutor-confirmed: bool,
    student-confirmed: bool,
    created-block: uint,
    completed-block: uint
  }
)

;; Student session history
(define-map student-sessions
  { student: principal, session-id: uint }
  { booked: bool }
)

;; Tutor ratings from students
(define-map ratings
  { tutor: principal, student: principal, session-id: uint }
  { rating: uint, feedback: (string-ascii 200), timestamp: uint }
)

;; Aggregated tutor rating data
(define-map tutor-rating-stats
  principal
  {
    total-ratings: uint,
    sum-ratings: uint,
    average-rating: uint
  }
)

;; Escrow balances for active sessions
(define-map escrow-balances
  uint
  { amount: uint, depositor: principal }
)

;; Tutor earnings ready for withdrawal
(define-map tutor-balances
  principal
  { available-balance: uint }
)

;; Tutor availability windows
(define-map availability-windows
  { tutor: principal, day-of-week: uint }
  { start-hour: uint, end-hour: uint, is-available: bool }
)

;; Student statistics
(define-map student-stats
  principal
  {
    total-sessions-booked: uint,
    total-sessions-completed: uint,
    total-spent: uint
  }
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-tutor-payment (amount uint))
  (- amount (calculate-platform-fee amount))
)

;; Read-Only Functions

(define-read-only (get-tutor-profile (tutor principal))
  (ok (map-get? tutors tutor))
)

(define-read-only (get-session-details (session-id uint))
  (ok (map-get? sessions session-id))
)

(define-read-only (get-tutor-rating (tutor principal))
  (ok (map-get? tutor-rating-stats tutor))
)

(define-read-only (get-student-stats (student principal))
  (ok (map-get? student-stats student))
)

(define-read-only (get-tutor-balance (tutor principal))
  (ok (get available-balance (default-to { available-balance: u0 } (map-get? tutor-balances tutor))))
)

(define-read-only (get-escrow-balance (session-id uint))
  (ok (map-get? escrow-balances session-id))
)

(define-read-only (get-availability-window (tutor principal) (day uint))
  (ok (map-get? availability-windows { tutor: tutor, day-of-week: day }))
)

(define-read-only (is-tutor-registered (tutor principal))
  (ok (is-some (map-get? tutors tutor)))
)

(define-read-only (get-session-rating (tutor principal) (student principal) (session-id uint))
  (ok (map-get? ratings { tutor: tutor, student: student, session-id: session-id }))
)

(define-read-only (calculate-average-rating (total-ratings uint) (sum-ratings uint))
  (if (> total-ratings u0)
    (ok (/ sum-ratings total-ratings))
    (ok u0)
  )
)

;; Public Functions

;; Tutor registration with profile details
(define-public (register-tutor (subject (string-ascii 100)) (hourly-rate uint) (bio (string-ascii 500)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? tutors caller)) err-already-exists)
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (ok (map-set tutors caller {
      subject-expertise: subject,
      hourly-rate: hourly-rate,
      total-sessions: u0,
      total-earnings: u0,
      is-available: true,
      registration-block: stacks-block-height,
      bio: bio
    }))
  )
)

;; Update tutor availability status
(define-public (update-availability (available bool))
  (let
    (
      (caller tx-sender)
      (tutor-data (unwrap! (map-get? tutors caller) err-not-found))
    )
    (ok (map-set tutors caller (merge tutor-data { is-available: available })))
  )
)

;; Set availability window for specific day
(define-public (set-availability-window (day-of-week uint) (start-hour uint) (end-hour uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-some (map-get? tutors caller)) err-not-found)
    (asserts! (and (< day-of-week u7) (< start-hour u24) (<= end-hour u24)) err-invalid-time)
    (asserts! (< start-hour end-hour) err-invalid-time)
    (ok (map-set availability-windows
      { tutor: caller, day-of-week: day-of-week }
      { start-hour: start-hour, end-hour: end-hour, is-available: true }
    ))
  )
)

;; Book a tutoring session with escrow deposit
(define-public (book-session (tutor principal) (scheduled-time uint) (duration-hours uint) (subject (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (tutor-data (unwrap! (map-get? tutors tutor) err-not-found))
      (session-id (+ (var-get session-id-nonce) u1))
      (total-cost (* (get hourly-rate tutor-data) duration-hours))
    )
    (asserts! (get is-available tutor-data) err-tutor-not-available)
    (asserts! (> duration-hours u0) err-invalid-amount)
    (asserts! (> total-cost u0) err-invalid-amount)
    (asserts! (> scheduled-time stacks-block-height) err-invalid-time)
    
    ;; Transfer tokens to contract escrow
    (try! (stx-transfer? total-cost caller (as-contract tx-sender)))
    
    ;; Create session record
    (map-set sessions session-id {
      tutor: tutor,
      student: caller,
      amount: total-cost,
      status: status-booked,
      scheduled-time: scheduled-time,
      duration-hours: duration-hours,
      subject: subject,
      tutor-confirmed: false,
      student-confirmed: false,
      created-block: stacks-block-height,
      completed-block: u0
    })
    
    ;; Record escrow
    (map-set escrow-balances session-id { amount: total-cost, depositor: caller })
    
    ;; Track student session
    (map-set student-sessions { student: caller, session-id: session-id } { booked: true })
    
    ;; Update student stats
    (let
      (
        (current-stats (default-to 
          { total-sessions-booked: u0, total-sessions-completed: u0, total-spent: u0 }
          (map-get? student-stats caller)
        ))
      )
      (map-set student-stats caller {
        total-sessions-booked: (+ (get total-sessions-booked current-stats) u1),
        total-sessions-completed: (get total-sessions-completed current-stats),
        total-spent: (+ (get total-spent current-stats) total-cost)
      })
    )
    
    (var-set session-id-nonce session-id)
    (ok session-id)
  )
)

;; Tutor confirms session was taught
(define-public (tutor-confirm-session (session-id uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
    )
    (asserts! (is-eq caller (get tutor session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) status-booked) err-invalid-status)
    (asserts! (not (get tutor-confirmed session-data)) err-already-confirmed)
    
    ;; Update session with tutor confirmation
    (map-set sessions session-id (merge session-data {
      tutor-confirmed: true,
      status: status-tutor-confirmed
    }))
    
    (ok true)
  )
)

;; Student confirms session completion and releases payment
(define-public (student-confirm-session (session-id uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (escrow-data (unwrap! (map-get? escrow-balances session-id) err-not-found))
      (tutor (get tutor session-data))
      (amount (get amount session-data))
      (tutor-payment (calculate-tutor-payment amount))
      (platform-fee (calculate-platform-fee amount))
    )
    (asserts! (is-eq caller (get student session-data)) err-unauthorized)
    (asserts! (or 
      (is-eq (get status session-data) status-booked)
      (is-eq (get status session-data) status-tutor-confirmed)
    ) err-invalid-status)
    (asserts! (not (get student-confirmed session-data)) err-already-confirmed)
    
    ;; Check if both parties confirmed
    (let
      (
        (both-confirmed (get tutor-confirmed session-data))
      )
      ;; Update session status
      (map-set sessions session-id (merge session-data {
        student-confirmed: true,
        status: (if both-confirmed status-completed status-student-confirmed),
        completed-block: stacks-block-height
      }))
      
      ;; If both confirmed, release payment
      (if both-confirmed
        (begin
          ;; Transfer payment to tutor
          (try! (as-contract (stx-transfer? tutor-payment tx-sender tutor)))
          
          ;; Update tutor balance and stats
          (let
            (
              (tutor-data (unwrap! (map-get? tutors tutor) err-not-found))
              (current-balance (get available-balance 
                (default-to { available-balance: u0 } (map-get? tutor-balances tutor))
              ))
            )
            (map-set tutors tutor (merge tutor-data {
              total-sessions: (+ (get total-sessions tutor-data) u1),
              total-earnings: (+ (get total-earnings tutor-data) tutor-payment)
            }))
            (map-set tutor-balances tutor { available-balance: (+ current-balance tutor-payment) })
          )
          
          ;; Update student completed sessions
          (let
            (
              (student-data (unwrap! (map-get? student-stats caller) err-not-found))
            )
            (map-set student-stats caller (merge student-data {
              total-sessions-completed: (+ (get total-sessions-completed student-data) u1)
            }))
          )
          
          ;; Clear escrow
          (map-delete escrow-balances session-id)
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Submit rating for completed session
(define-public (rate-tutor (session-id uint) (rating uint) (feedback (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (tutor (get tutor session-data))
    )
    (asserts! (is-eq caller (get student session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) status-completed) err-invalid-status)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Store rating
    (map-set ratings
      { tutor: tutor, student: caller, session-id: session-id }
      { rating: rating, feedback: feedback, timestamp: stacks-block-height }
    )
    
    ;; Update tutor rating stats
    (let
      (
        (current-stats (default-to
          { total-ratings: u0, sum-ratings: u0, average-rating: u0 }
          (map-get? tutor-rating-stats tutor)
        ))
        (new-total (+ (get total-ratings current-stats) u1))
        (new-sum (+ (get sum-ratings current-stats) rating))
      )
      (map-set tutor-rating-stats tutor {
        total-ratings: new-total,
        sum-ratings: new-sum,
        average-rating: (/ new-sum new-total)
      })
    )
    
    (ok true)
  )
)

;; Cancel session before scheduled time
(define-public (cancel-session (session-id uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (escrow-data (unwrap! (map-get? escrow-balances session-id) err-not-found))
      (amount (get amount escrow-data))
    )
    (asserts! (is-eq caller (get student session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) status-booked) err-cannot-cancel)
    (asserts! (< stacks-block-height (get scheduled-time session-data)) err-cannot-cancel)
    
    ;; Refund student
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    
    ;; Update session status
    (map-set sessions session-id (merge session-data {
      status: status-cancelled
    }))
    
    ;; Clear escrow
    (map-delete escrow-balances session-id)
    
    (ok true)
  )
)

;; Withdraw accumulated earnings
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (caller tx-sender)
      (balance-data (unwrap! (map-get? tutor-balances caller) err-not-found))
      (available (get available-balance balance-data))
    )
    (asserts! (is-some (map-get? tutors caller)) err-not-found)
    (asserts! (>= available amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Update balance
    (map-set tutor-balances caller { available-balance: (- available amount) })
    
    ;; Transfer to tutor (already in their balance from completed sessions)
    (ok true)
  )
)

;; Update hourly rate
(define-public (update-hourly-rate (new-rate uint))
  (let
    (
      (caller tx-sender)
      (tutor-data (unwrap! (map-get? tutors caller) err-not-found))
    )
    (asserts! (> new-rate u0) err-invalid-amount)
    (ok (map-set tutors caller (merge tutor-data { hourly-rate: new-rate })))
  )
)

;; Update tutor bio
(define-public (update-bio (new-bio (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (tutor-data (unwrap! (map-get? tutors caller) err-not-found))
    )
    (ok (map-set tutors caller (merge tutor-data { bio: new-bio })))
  )
)

;; title: tutoring-platform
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


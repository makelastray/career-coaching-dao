;; Career Coaching DAO Contract
;; A decentralized platform for verified career coaches with automated payment handling

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-session-not-pending (err u105))
(define-constant err-session-not-completed (err u106))
(define-constant err-already-rated (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-invalid-rating (err u109))
(define-constant err-not-coach (err u110))
(define-constant err-transfer-failed (err u111))
(define-constant err-invalid-status (err u112))

(define-constant platform-fee-percent u5)
(define-constant verification-threshold u5)

;; Data Variables
(define-data-var next-session-id uint u1)
(define-data-var platform-balance uint u0)

;; Data Maps
(define-map coaches
  principal
  {
    name: (string-ascii 50),
    bio: (string-utf8 500),
    hourly-rate: uint,
    total-earnings: uint,
    available-balance: uint,
    sessions-completed: uint,
    total-ratings: uint,
    rating-sum: uint,
    is-verified: bool,
    registered-at: uint
  }
)

(define-map sessions
  uint
  {
    coach: principal,
    client: principal,
    amount: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map ratings
  uint
  {
    session-id: uint,
    rating: uint,
    comment: (string-utf8 500),
    rated-at: uint
  }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

(define-private (calculate-coach-payment (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (update-coach-verification (coach principal))
  (let
    (
      (coach-data (unwrap! (map-get? coaches coach) false))
      (total-ratings (get total-ratings coach-data))
    )
    (if (>= total-ratings verification-threshold)
      (map-set coaches coach (merge coach-data { is-verified: true }))
      true
    )
  )
)

;; Public Functions

;; Register as a coach
(define-public (register-coach (name (string-ascii 50)) (bio (string-utf8 500)) (hourly-rate uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? coaches caller)) err-already-exists)
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (ok (map-set coaches caller
      {
        name: name,
        bio: bio,
        hourly-rate: hourly-rate,
        total-earnings: u0,
        available-balance: u0,
        sessions-completed: u0,
        total-ratings: u0,
        rating-sum: u0,
        is-verified: false,
        registered-at: stacks-block-height
      }
    ))
  )
)

;; Book a coaching session
(define-public (book-session (coach principal) (amount uint))
  (let
    (
      (caller tx-sender)
      (session-id (var-get next-session-id))
      (coach-data (unwrap! (map-get? coaches coach) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq caller coach)) err-unauthorized)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    ;; Create session record
    (map-set sessions session-id
      {
        coach: coach,
        client: caller,
        amount: amount,
        status: "pending",
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    ;; Increment session ID
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Complete a session (client only)
(define-public (complete-session (session-id uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (coach (get coach session-data))
      (amount (get amount session-data))
      (coach-data (unwrap! (map-get? coaches coach) err-not-found))
      (platform-fee (calculate-platform-fee amount))
      (coach-payment (calculate-coach-payment amount))
    )
    (asserts! (is-eq caller (get client session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) "pending") err-session-not-pending)
    
    ;; Update session status
    (map-set sessions session-id
      (merge session-data
        {
          status: "completed",
          completed-at: (some stacks-block-height)
        }
      )
    )
    
    ;; Update coach earnings and balance
    (map-set coaches coach
      (merge coach-data
        {
          total-earnings: (+ (get total-earnings coach-data) coach-payment),
          available-balance: (+ (get available-balance coach-data) coach-payment),
          sessions-completed: (+ (get sessions-completed coach-data) u1)
        }
      )
    )
    
    ;; Update platform balance
    (var-set platform-balance (+ (var-get platform-balance) platform-fee))
    
    (ok true)
  )
)

;; Rate a coach after session completion
(define-public (rate-coach (session-id uint) (rating uint) (comment (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (coach (get coach session-data))
      (coach-data (unwrap! (map-get? coaches coach) err-not-found))
    )
    (asserts! (is-eq caller (get client session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) "completed") err-session-not-completed)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! (is-none (map-get? ratings session-id)) err-already-rated)
    
    ;; Store rating
    (map-set ratings session-id
      {
        session-id: session-id,
        rating: rating,
        comment: comment,
        rated-at: stacks-block-height
      }
    )
    
    ;; Update coach ratings
    (map-set coaches coach
      (merge coach-data
        {
          total-ratings: (+ (get total-ratings coach-data) u1),
          rating-sum: (+ (get rating-sum coach-data) rating)
        }
      )
    )
    
    ;; Check and update verification status
    (update-coach-verification coach)
    
    (ok true)
  )
)

;; Cancel a session and refund (only if pending)
(define-public (cancel-session (session-id uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? sessions session-id) err-not-found))
      (client (get client session-data))
      (amount (get amount session-data))
    )
    (asserts! (is-eq caller client) err-unauthorized)
    (asserts! (is-eq (get status session-data) "pending") err-session-not-pending)
    
    ;; Update session status
    (map-set sessions session-id
      (merge session-data { status: "cancelled" })
    )
    
    ;; Refund client
    (try! (as-contract (stx-transfer? amount tx-sender client)))
    
    (ok true)
  )
)

;; Withdraw earnings (coach only)
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (caller tx-sender)
      (coach-data (unwrap! (map-get? coaches caller) err-not-coach))
      (available (get available-balance coach-data))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount available) err-insufficient-balance)
    
    ;; Update coach balance
    (map-set coaches caller
      (merge coach-data
        {
          available-balance: (- available amount)
        }
      )
    )
    
    ;; Transfer funds to coach
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    
    (ok true)
  )
)

;; Update coach hourly rate
(define-public (update-coach-rate (new-rate uint))
  (let
    (
      (caller tx-sender)
      (coach-data (unwrap! (map-get? coaches caller) err-not-coach))
    )
    (asserts! (> new-rate u0) err-invalid-amount)
    (ok (map-set coaches caller
      (merge coach-data { hourly-rate: new-rate })
    ))
  )
)

;; Update coach profile
(define-public (update-coach-profile (name (string-ascii 50)) (bio (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (coach-data (unwrap! (map-get? coaches caller) err-not-coach))
    )
    (ok (map-set coaches caller
      (merge coach-data
        {
          name: name,
          bio: bio
        }
      )
    ))
  )
)

;; Withdraw platform fees (admin only)
(define-public (withdraw-platform-fees (amount uint))
  (let
    (
      (balance (var-get platform-balance))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount balance) err-insufficient-balance)
    
    (var-set platform-balance (- balance amount))
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get coach details
(define-read-only (get-coach (coach principal))
  (ok (unwrap! (map-get? coaches coach) err-not-found))
)

;; Get session details
(define-read-only (get-session (session-id uint))
  (ok (unwrap! (map-get? sessions session-id) err-not-found))
)

;; Get rating for a session
(define-read-only (get-rating (session-id uint))
  (ok (map-get? ratings session-id))
)

;; Check if coach is verified
(define-read-only (is-coach-verified (coach principal))
  (match (map-get? coaches coach)
    coach-data (ok (get is-verified coach-data))
    err-not-found
  )
)

;; Get coach average rating
(define-read-only (get-coach-average-rating (coach principal))
  (match (map-get? coaches coach)
    coach-data
      (if (> (get total-ratings coach-data) u0)
        (ok (/ (get rating-sum coach-data) (get total-ratings coach-data)))
        (ok u0)
      )
    err-not-found
  )
)

;; Get platform balance
(define-read-only (get-platform-balance)
  (ok (var-get platform-balance))
)

;; Get next session ID
(define-read-only (get-next-session-id)
  (ok (var-get next-session-id))
)

;; Get coach statistics
(define-read-only (get-coach-stats (coach principal))
  (match (map-get? coaches coach)
    coach-data
      (ok {
        sessions-completed: (get sessions-completed coach-data),
        total-earnings: (get total-earnings coach-data),
        available-balance: (get available-balance coach-data),
        total-ratings: (get total-ratings coach-data),
        average-rating: (if (> (get total-ratings coach-data) u0)
                          (/ (get rating-sum coach-data) (get total-ratings coach-data))
                          u0),
        is-verified: (get is-verified coach-data),
        hourly-rate: (get hourly-rate coach-data)
      })
    err-not-found
  )
)

;; Check if address is registered coach
(define-read-only (is-registered-coach (address principal))
  (ok (is-some (map-get? coaches address)))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percent)
  (ok platform-fee-percent)
)

;; Get verification threshold
(define-read-only (get-verification-threshold)
  (ok verification-threshold)
)

;; title: career-coaching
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


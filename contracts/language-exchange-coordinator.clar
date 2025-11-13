;; Language Exchange Coordinator Smart Contract
;; Manages language learner matching, session scheduling, proficiency tracking, and cultural exchange programs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-session-conflict (err u105))
(define-constant err-already-rated (err u106))

;; Data Variables
(define-data-var total-speakers uint u0)
(define-data-var total-learners uint u0)
(define-data-var total-sessions uint u0)
(define-data-var total-events uint u0)
(define-data-var platform-fee uint u2)

;; Data Maps
(define-map native-speakers
  principal
  {
    native-language: (string-ascii 50),
    learning-language: (string-ascii 50),
    teaching-areas: (string-ascii 200),
    verified: bool,
    total-sessions: uint,
    rating-sum: uint,
    rating-count: uint,
    active: bool
  }
)

(define-map learners
  principal
  {
    target-language: (string-ascii 50),
    proficiency-level: (string-ascii 20),
    learning-goals: (string-ascii 200),
    total-sessions: uint,
    total-hours: uint,
    enrollment-block: uint,
    active: bool
  }
)

(define-map exchange-sessions
  uint
  {
    speaker: principal,
    learner: principal,
    language: (string-ascii 50),
    scheduled-time: uint,
    duration-minutes: uint,
    topic: (string-ascii 100),
    completed: bool,
    speaker-rating: uint,
    learner-rating: uint,
    notes: (string-ascii 500)
  }
)

(define-map proficiency-assessments
  { learner: principal, assessment-id: uint }
  {
    language: (string-ascii 50),
    level: (string-ascii 20),
    score: uint,
    assessed-by: principal,
    assessment-date: uint,
    notes: (string-ascii 200)
  }
)

(define-map achievements
  { learner: principal, achievement-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 200),
    earned-date: uint,
    verified: bool
  }
)

(define-map cultural-events
  uint
  {
    organizer: principal,
    title: (string-ascii 100),
    language-focus: (string-ascii 50),
    event-date: uint,
    max-participants: uint,
    participant-count: uint,
    status: (string-ascii 20)
  }
)

(define-map event-registrations
  { event-id: uint, participant: principal }
  { registered: bool, attended: bool }
)

(define-map language-pairs
  { native: (string-ascii 50), target: (string-ascii 50) }
  { pair-count: uint, active: bool }
)

;; Private Functions
(define-private (calculate-average-rating (sum uint) (count uint))
  (if (> count u0)
    (/ sum count)
    u0
  )
)

;; Public Functions - Speaker Management
(define-public (register-speaker (native-lang (string-ascii 50)) (learning-lang (string-ascii 50)) (teaching-areas (string-ascii 200)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? native-speakers caller)) err-already-exists)
    (asserts! (> (len native-lang) u0) err-invalid-input)
    (map-set native-speakers
      caller
      {
        native-language: native-lang,
        learning-language: learning-lang,
        teaching-areas: teaching-areas,
        verified: false,
        total-sessions: u0,
        rating-sum: u0,
        rating-count: u0,
        active: true
      }
    )
    (var-set total-speakers (+ (var-get total-speakers) u1))
    (ok true)
  )
)

(define-public (verify-speaker (speaker principal))
  (let
    (
      (speaker-data (unwrap! (map-get? native-speakers speaker) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set native-speakers
      speaker
      (merge speaker-data { verified: true })
    )
    (ok true)
  )
)

(define-public (update-teaching-areas (new-areas (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (speaker-data (unwrap! (map-get? native-speakers caller) err-not-found))
    )
    (map-set native-speakers
      caller
      (merge speaker-data { teaching-areas: new-areas })
    )
    (ok true)
  )
)

;; Public Functions - Learner Management
(define-public (enroll-learner (target-lang (string-ascii 50)) (level (string-ascii 20)) (goals (string-ascii 200)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? learners caller)) err-already-exists)
    (asserts! (> (len target-lang) u0) err-invalid-input)
    (map-set learners
      caller
      {
        target-language: target-lang,
        proficiency-level: level,
        learning-goals: goals,
        total-sessions: u0,
        total-hours: u0,
        enrollment-block: stacks-block-height,
        active: true
      }
    )
    (var-set total-learners (+ (var-get total-learners) u1))
    (ok true)
  )
)

(define-public (update-proficiency-level (new-level (string-ascii 20)))
  (let
    (
      (caller tx-sender)
      (learner-data (unwrap! (map-get? learners caller) err-not-found))
    )
    (map-set learners
      caller
      (merge learner-data { proficiency-level: new-level })
    )
    (ok true)
  )
)

;; Public Functions - Session Management
(define-public (schedule-session (speaker principal) (language (string-ascii 50)) (scheduled-time uint) (duration uint) (topic (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (session-id (+ (var-get total-sessions) u1))
      (speaker-data (unwrap! (map-get? native-speakers speaker) err-not-found))
      (learner-data (unwrap! (map-get? learners caller) err-not-found))
    )
    (asserts! (get verified speaker-data) err-unauthorized)
    (asserts! (get active speaker-data) err-unauthorized)
    (asserts! (get active learner-data) err-unauthorized)
    (map-set exchange-sessions
      session-id
      {
        speaker: speaker,
        learner: caller,
        language: language,
        scheduled-time: scheduled-time,
        duration-minutes: duration,
        topic: topic,
        completed: false,
        speaker-rating: u0,
        learner-rating: u0,
        notes: ""
      }
    )
    (var-set total-sessions session-id)
    (ok session-id)
  )
)

(define-public (complete-session (session-id uint) (notes (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? exchange-sessions session-id) err-not-found))
      (speaker-data (unwrap! (map-get? native-speakers (get speaker session-data)) err-not-found))
      (learner-data (unwrap! (map-get? learners (get learner session-data)) err-not-found))
    )
    (asserts! (or (is-eq caller (get speaker session-data)) (is-eq caller (get learner session-data))) err-unauthorized)
    (asserts! (not (get completed session-data)) err-already-rated)
    (map-set exchange-sessions
      session-id
      (merge session-data { completed: true, notes: notes })
    )
    (map-set native-speakers
      (get speaker session-data)
      (merge speaker-data { total-sessions: (+ (get total-sessions speaker-data) u1) })
    )
    (map-set learners
      (get learner session-data)
      (merge learner-data {
        total-sessions: (+ (get total-sessions learner-data) u1),
        total-hours: (+ (get total-hours learner-data) (/ (get duration-minutes session-data) u60))
      })
    )
    (ok true)
  )
)

(define-public (rate-speaker (session-id uint) (rating uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? exchange-sessions session-id) err-not-found))
      (speaker-data (unwrap! (map-get? native-speakers (get speaker session-data)) err-not-found))
    )
    (asserts! (is-eq caller (get learner session-data)) err-unauthorized)
    (asserts! (get completed session-data) err-session-conflict)
    (asserts! (<= rating u5) err-invalid-input)
    (asserts! (> rating u0) err-invalid-input)
    (map-set exchange-sessions
      session-id
      (merge session-data { speaker-rating: rating })
    )
    (map-set native-speakers
      (get speaker session-data)
      (merge speaker-data {
        rating-sum: (+ (get rating-sum speaker-data) rating),
        rating-count: (+ (get rating-count speaker-data) u1)
      })
    )
    (ok true)
  )
)

(define-public (rate-learner (session-id uint) (rating uint))
  (let
    (
      (caller tx-sender)
      (session-data (unwrap! (map-get? exchange-sessions session-id) err-not-found))
    )
    (asserts! (is-eq caller (get speaker session-data)) err-unauthorized)
    (asserts! (get completed session-data) err-session-conflict)
    (asserts! (<= rating u5) err-invalid-input)
    (asserts! (> rating u0) err-invalid-input)
    (map-set exchange-sessions
      session-id
      (merge session-data { learner-rating: rating })
    )
    (ok true)
  )
)

;; Public Functions - Proficiency Assessment
(define-public (record-assessment (learner principal) (assessment-id uint) (language (string-ascii 50)) (level (string-ascii 20)) (score uint) (notes (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (speaker-data (unwrap! (map-get? native-speakers caller) err-not-found))
    )
    (asserts! (get verified speaker-data) err-unauthorized)
    (asserts! (<= score u100) err-invalid-input)
    (map-set proficiency-assessments
      { learner: learner, assessment-id: assessment-id }
      {
        language: language,
        level: level,
        score: score,
        assessed-by: caller,
        assessment-date: stacks-block-height,
        notes: notes
      }
    )
    (ok true)
  )
)

;; Public Functions - Achievement System
(define-public (award-achievement (learner principal) (achievement-id uint) (title (string-ascii 100)) (description (string-ascii 200)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (map-set achievements
      { learner: learner, achievement-id: achievement-id }
      {
        title: title,
        description: description,
        earned-date: stacks-block-height,
        verified: true
      }
    )
    (ok true)
  )
)

;; Public Functions - Cultural Events
(define-public (create-cultural-event (title (string-ascii 100)) (language (string-ascii 50)) (event-date uint) (max-participants uint))
  (let
    (
      (caller tx-sender)
      (event-id (+ (var-get total-events) u1))
      (speaker-data (unwrap! (map-get? native-speakers caller) err-not-found))
    )
    (asserts! (get verified speaker-data) err-unauthorized)
    (map-set cultural-events
      event-id
      {
        organizer: caller,
        title: title,
        language-focus: language,
        event-date: event-date,
        max-participants: max-participants,
        participant-count: u0,
        status: "scheduled"
      }
    )
    (var-set total-events event-id)
    (ok event-id)
  )
)

(define-public (register-for-event (event-id uint))
  (let
    (
      (caller tx-sender)
      (event-data (unwrap! (map-get? cultural-events event-id) err-not-found))
    )
    (asserts! (< (get participant-count event-data) (get max-participants event-data)) err-session-conflict)
    (map-set event-registrations
      { event-id: event-id, participant: caller }
      { registered: true, attended: false }
    )
    (map-set cultural-events
      event-id
      (merge event-data { participant-count: (+ (get participant-count event-data) u1) })
    )
    (ok true)
  )
)

(define-public (mark-attendance (event-id uint) (participant principal))
  (let
    (
      (caller tx-sender)
      (event-data (unwrap! (map-get? cultural-events event-id) err-not-found))
      (registration (unwrap! (map-get? event-registrations { event-id: event-id, participant: participant }) err-not-found))
    )
    (asserts! (is-eq caller (get organizer event-data)) err-unauthorized)
    (map-set event-registrations
      { event-id: event-id, participant: participant }
      (merge registration { attended: true })
    )
    (ok true)
  )
)

;; Public Functions - Platform Management
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-input)
    (var-set platform-fee new-fee)
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-speaker (speaker principal))
  (map-get? native-speakers speaker)
)

(define-read-only (get-learner (learner principal))
  (map-get? learners learner)
)

(define-read-only (get-session (session-id uint))
  (map-get? exchange-sessions session-id)
)

(define-read-only (get-assessment (learner principal) (assessment-id uint))
  (map-get? proficiency-assessments { learner: learner, assessment-id: assessment-id })
)

(define-read-only (get-achievement (learner principal) (achievement-id uint))
  (map-get? achievements { learner: learner, achievement-id: achievement-id })
)

(define-read-only (get-cultural-event (event-id uint))
  (map-get? cultural-events event-id)
)

(define-read-only (get-event-registration (event-id uint) (participant principal))
  (map-get? event-registrations { event-id: event-id, participant: participant })
)

(define-read-only (get-speaker-rating (speaker principal))
  (let
    (
      (speaker-data (unwrap! (map-get? native-speakers speaker) err-not-found))
    )
    (ok (calculate-average-rating (get rating-sum speaker-data) (get rating-count speaker-data)))
  )
)

(define-read-only (get-platform-stats)
  (ok {
    total-speakers: (var-get total-speakers),
    total-learners: (var-get total-learners),
    total-sessions: (var-get total-sessions),
    total-events: (var-get total-events),
    platform-fee: (var-get platform-fee)
  })
)

;; title: language-exchange-coordinator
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


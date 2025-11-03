(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_REGISTERED (err u101))
(define-constant ERR_NOT_REGISTERED (err u102))
(define-constant ERR_INVALID_ORGAN (err u103))
(define-constant ERR_INVALID_BLOOD_TYPE (err u104))
(define-constant ERR_INVALID_PRIORITY (err u105))
(define-constant ERR_ALREADY_MATCHED (err u106))
(define-constant ERR_NOT_FOUND (err u107))
(define-constant ERR_NO_NOTIFICATIONS (err u108))
(define-constant ERR_NOTIFICATION_NOT_FOUND (err u109))

(define-constant ERR_NOT_MEDICAL_PROFESSIONAL (err u110))
(define-constant ERR_OVERRIDE_EXPIRED (err u111))
(define-constant ERR_OVERRIDE_EXISTS (err u112))
(define-constant EMERGENCY_DURATION u144)

(define-constant ERR_INVALID_TIMEFRAME (err u120))
(define-constant ERR_WINDOW_NOT_FOUND (err u121))
(define-constant ERR_WINDOW_EXPIRED (err u122))


(define-constant ERR_REVOCATION_NOT_FOUND (err u130))
(define-constant ERR_COOLING_PERIOD_ACTIVE (err u131))
(define-constant ERR_ORGAN_NOT_REGISTERED (err u132))

(define-constant REVOCATION_COOLING_PERIOD u144)

(define-data-var next-revocation-id uint u1)

(define-data-var next-window-id uint u1)


(define-data-var next-override-id uint u1)

(define-data-var next-notification-id uint u1)

(define-data-var next-donor-id uint u1)
(define-data-var next-recipient-id uint u1)
(define-data-var next-match-id uint u1)

(define-map donors
  uint
  {
    wallet: principal,
    name: (string-ascii 50),
    age: uint,
    blood-type: (string-ascii 3),
    organs: (list 10 (string-ascii 20)),
    registration-block: uint,
    active: bool
  }
)

(define-map recipients
  uint
  {
    wallet: principal,
    name: (string-ascii 50),
    age: uint,
    blood-type: (string-ascii 3),
    needed-organ: (string-ascii 20),
    priority-score: uint,
    registration-block: uint,
    matched: bool
  }
)

(define-map matches
  uint
  {
    donor-id: uint,
    recipient-id: uint,
    organ: (string-ascii 20),
    match-block: uint,
    confirmed: bool
  }
)

(define-map donor-by-wallet principal uint)
(define-map recipient-by-wallet principal uint)

(define-read-only (is-valid-blood-type (blood-type (string-ascii 3)))
  (or
    (is-eq blood-type "A+")
    (is-eq blood-type "A-")
    (is-eq blood-type "B+")
    (is-eq blood-type "B-")
    (is-eq blood-type "AB+")
    (is-eq blood-type "AB-")
    (is-eq blood-type "O+")
    (is-eq blood-type "O-")
  )
)

(define-read-only (is-valid-organ (organ (string-ascii 20)))
  (or
    (is-eq organ "heart")
    (is-eq organ "liver")
    (is-eq organ "kidney")
    (is-eq organ "lung")
    (is-eq organ "pancreas")
    (is-eq organ "cornea")
    (is-eq organ "bone")
    (is-eq organ "skin")
  )
)

(define-read-only (blood-compatible (donor-type (string-ascii 3)) (recipient-type (string-ascii 3)))
  (or
    (is-eq donor-type "O-")
    (is-eq donor-type recipient-type)
    (and (is-eq donor-type "O+") (or (is-eq recipient-type "A+") (is-eq recipient-type "B+") (is-eq recipient-type "AB+") (is-eq recipient-type "O+")))
    (and (is-eq donor-type "A-") (or (is-eq recipient-type "A+") (is-eq recipient-type "A-") (is-eq recipient-type "AB+") (is-eq recipient-type "AB-")))
    (and (is-eq donor-type "B-") (or (is-eq recipient-type "B+") (is-eq recipient-type "B-") (is-eq recipient-type "AB+") (is-eq recipient-type "AB-")))
    (and (is-eq donor-type "A+") (or (is-eq recipient-type "A+") (is-eq recipient-type "AB+")))
    (and (is-eq donor-type "B+") (or (is-eq recipient-type "B+") (is-eq recipient-type "AB+")))
    (and (is-eq donor-type "AB-") (or (is-eq recipient-type "AB+") (is-eq recipient-type "AB-")))
  )
)

(define-public (register-donor (name (string-ascii 50)) (age uint) (blood-type (string-ascii 3)) (organs (list 10 (string-ascii 20))))
  (let
    (
      (donor-id (var-get next-donor-id))
      (existing-donor (map-get? donor-by-wallet tx-sender))
    )
    (asserts! (is-none existing-donor) ERR_ALREADY_REGISTERED)
    (asserts! (is-valid-blood-type blood-type) ERR_INVALID_BLOOD_TYPE)
    (asserts! (> (len organs) u0) ERR_INVALID_ORGAN)
    (map-set donors donor-id {
      wallet: tx-sender,
      name: name,
      age: age,
      blood-type: blood-type,
      organs: organs,
      registration-block: stacks-block-height,
      active: true
    })
    (map-set donor-by-wallet tx-sender donor-id)
    (var-set next-donor-id (+ donor-id u1))
    (ok donor-id)
  )
)

(define-public (register-recipient (name (string-ascii 50)) (age uint) (blood-type (string-ascii 3)) (needed-organ (string-ascii 20)) (priority-score uint))
  (let
    (
      (recipient-id (var-get next-recipient-id))
      (existing-recipient (map-get? recipient-by-wallet tx-sender))
    )
    (asserts! (is-none existing-recipient) ERR_ALREADY_REGISTERED)
    (asserts! (is-valid-blood-type blood-type) ERR_INVALID_BLOOD_TYPE)
    (asserts! (is-valid-organ needed-organ) ERR_INVALID_ORGAN)
    (asserts! (<= priority-score u100) ERR_INVALID_PRIORITY)
    (map-set recipients recipient-id {
      wallet: tx-sender,
      name: name,
      age: age,
      blood-type: blood-type,
      needed-organ: needed-organ,
      priority-score: priority-score,
      registration-block: stacks-block-height,
      matched: false
    })
    (map-set recipient-by-wallet tx-sender recipient-id)
    (var-set next-recipient-id (+ recipient-id u1))
    (ok recipient-id)
  )
)

(define-public (create-match (donor-id uint) (recipient-id uint) (organ (string-ascii 20)))
  (let
    (
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
      (recipient (unwrap! (map-get? recipients recipient-id) ERR_NOT_FOUND))
      (match-id (var-get next-match-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (get active donor) ERR_NOT_REGISTERED)
    (asserts! (not (get matched recipient)) ERR_ALREADY_MATCHED)
    (asserts! (is-valid-organ organ) ERR_INVALID_ORGAN)
    (asserts! (blood-compatible (get blood-type donor) (get blood-type recipient)) ERR_INVALID_BLOOD_TYPE)
    (asserts! (is-some (index-of (get organs donor) organ)) ERR_INVALID_ORGAN)
    (asserts! (is-eq (get needed-organ recipient) organ) ERR_INVALID_ORGAN)
    (map-set matches match-id {
      donor-id: donor-id,
      recipient-id: recipient-id,
      organ: organ,
      match-block: stacks-block-height,
      confirmed: false
    })
    (map-set recipients recipient-id (merge recipient { matched: true }))
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

(define-public (confirm-match (match-id uint))
  (let
    (
      (match-data (unwrap! (map-get? matches match-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set matches match-id (merge match-data { confirmed: true }))
    (ok true)
  )
)

(define-public (deactivate-donor)
  (let
    (
      (donor-id (unwrap! (map-get? donor-by-wallet tx-sender) ERR_NOT_REGISTERED))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
    )
    (map-set donors donor-id (merge donor { active: false }))
    (ok true)
  )
)

(define-read-only (get-donor (donor-id uint))
  (map-get? donors donor-id)
)

(define-read-only (get-recipient (recipient-id uint))
  (map-get? recipients recipient-id)
)

(define-read-only (get-match (match-id uint))
  (map-get? matches match-id)
)

(define-read-only (get-donor-by-wallet (wallet principal))
  (match (map-get? donor-by-wallet wallet)
    donor-id (map-get? donors donor-id)
    none
  )
)

(define-read-only (get-recipient-by-wallet (wallet principal))
  (match (map-get? recipient-by-wallet wallet)
    recipient-id (map-get? recipients recipient-id)
    none
  )
)

(define-read-only (get-total-donors)
  (- (var-get next-donor-id) u1)
)

(define-read-only (get-total-recipients)
  (- (var-get next-recipient-id) u1)
)

(define-read-only (get-total-matches)
  (- (var-get next-match-id) u1)
)


(define-map notifications
  uint
  {
    donor-id: uint,
    recipient-id: uint,
    organ: (string-ascii 20),
    match-id: uint,
    notification-block: uint,
    message: (string-ascii 100),
    read: bool
  }
)

(define-map donor-notifications
  uint
  (list 20 uint)
)

(define-public (create-notification (donor-id uint) (recipient-id uint) (organ (string-ascii 20)) (match-id uint))
  (let
    (
      (notification-id (var-get next-notification-id))
      (current-notifications (default-to (list) (map-get? donor-notifications donor-id)))
      (message (concat "Your " (concat organ " matched with recipient #")))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set notifications notification-id {
      donor-id: donor-id,
      recipient-id: recipient-id,
      organ: organ,
      match-id: match-id,
      notification-block: stacks-block-height,
      message: message,
      read: false
    })
    (map-set donor-notifications donor-id (unwrap! (as-max-len? (append current-notifications notification-id) u20) ERR_NO_NOTIFICATIONS))
    (var-set next-notification-id (+ notification-id u1))
    (ok notification-id)
  )
)

(define-public (mark-notification-read (notification-id uint))
  (let
    (
      (notification (unwrap! (map-get? notifications notification-id) ERR_NOTIFICATION_NOT_FOUND))
      (donor-id (get donor-id notification))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get wallet donor)) ERR_UNAUTHORIZED)
    (map-set notifications notification-id (merge notification { read: true }))
    (ok true)
  )
)

(define-read-only (get-donor-notifications (donor-id uint))
  (map-get? donor-notifications donor-id)
)

(define-read-only (get-notification (notification-id uint))
  (map-get? notifications notification-id)
)

(define-read-only (get-unread-notifications (donor-id uint))
  (let
    (
      (notification-ids (default-to (list) (map-get? donor-notifications donor-id)))
    )
    (filter is-notification-unread notification-ids)
  )
)

(define-read-only (is-notification-unread (notification-id uint))
  (match (map-get? notifications notification-id)
    notification (not (get read notification))
    false
  )
)

(define-read-only (get-total-notifications)
  (- (var-get next-notification-id) u1)
)

(define-map medical-professionals principal bool)

(define-map emergency-overrides
  uint
  {
    recipient-id: uint,
    medical-authority: principal,
    reason: (string-ascii 100),
    created-block: uint,
    expires-block: uint,
    active: bool
  }
)

(define-map recipient-override-map uint uint)

(define-public (authorize-medical-professional (professional principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set medical-professionals professional true)
    (ok true)
  )
)

(define-public (create-emergency-override (recipient-id uint) (reason (string-ascii 100)))
  (let
    (
      (override-id (var-get next-override-id))
      (recipient (unwrap! (map-get? recipients recipient-id) ERR_NOT_FOUND))
      (existing-override (map-get? recipient-override-map recipient-id))
      (expiry-block (+ stacks-block-height EMERGENCY_DURATION))
    )
    (asserts! (default-to false (map-get? medical-professionals tx-sender)) ERR_NOT_MEDICAL_PROFESSIONAL)
    (asserts! (is-none existing-override) ERR_OVERRIDE_EXISTS)
    (asserts! (not (get matched recipient)) ERR_ALREADY_MATCHED)
    (map-set emergency-overrides override-id {
      recipient-id: recipient-id,
      medical-authority: tx-sender,
      reason: reason,
      created-block: stacks-block-height,
      expires-block: expiry-block,
      active: true
    })
    (map-set recipient-override-map recipient-id override-id)
    (var-set next-override-id (+ override-id u1))
    (ok override-id)
  )
)

(define-public (emergency-match (donor-id uint) (recipient-id uint) (organ (string-ascii 20)))
  (let
    (
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
      (recipient (unwrap! (map-get? recipients recipient-id) ERR_NOT_FOUND))
      (override-id (unwrap! (map-get? recipient-override-map recipient-id) ERR_NOT_FOUND))
      (override-data (unwrap! (map-get? emergency-overrides override-id) ERR_NOT_FOUND))
      (match-id (var-get next-match-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (get active override-data) ERR_OVERRIDE_EXPIRED)
    (asserts! (< stacks-block-height (get expires-block override-data)) ERR_OVERRIDE_EXPIRED)
    (asserts! (get active donor) ERR_NOT_REGISTERED)
    (asserts! (not (get matched recipient)) ERR_ALREADY_MATCHED)
    (asserts! (is-valid-organ organ) ERR_INVALID_ORGAN)
    (asserts! (is-some (index-of (get organs donor) organ)) ERR_INVALID_ORGAN)
    (map-set matches match-id {
      donor-id: donor-id,
      recipient-id: recipient-id,
      organ: organ,
      match-block: stacks-block-height,
      confirmed: false
    })
    (map-set recipients recipient-id (merge recipient { matched: true }))
    (map-set emergency-overrides override-id (merge override-data { active: false }))
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

(define-read-only (get-emergency-override (override-id uint))
  (map-get? emergency-overrides override-id)
)

(define-read-only (is-override-active (recipient-id uint))
  (match (map-get? recipient-override-map recipient-id)
    override-id (match (map-get? emergency-overrides override-id)
      override-data (and 
        (get active override-data) 
        (< stacks-block-height (get expires-block override-data))
      )
      false
    )
    false
  )
)



(define-map availability-windows
  uint
  {
    donor-id: uint,
    organ: (string-ascii 20),
    available-from: uint,
    available-until: uint,
    created-block: uint,
    active: bool
  }
)

(define-map donor-windows
  uint
  (list 5 uint)
)

(define-public (set-organ-availability (organ (string-ascii 20)) (available-from uint) (available-until uint))
  (let
    (
      (donor-id (unwrap! (map-get? donor-by-wallet tx-sender) ERR_NOT_REGISTERED))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
      (window-id (var-get next-window-id))
      (current-windows (default-to (list) (map-get? donor-windows donor-id)))
    )
    (asserts! (get active donor) ERR_NOT_REGISTERED)
    (asserts! (is-valid-organ organ) ERR_INVALID_ORGAN)
    (asserts! (is-some (index-of (get organs donor) organ)) ERR_INVALID_ORGAN)
    (asserts! (> available-until available-from) ERR_INVALID_TIMEFRAME)
    (asserts! (> available-from stacks-block-height) ERR_INVALID_TIMEFRAME)
    (map-set availability-windows window-id {
      donor-id: donor-id,
      organ: organ,
      available-from: available-from,
      available-until: available-until,
      created-block: stacks-block-height,
      active: true
    })
    (map-set donor-windows donor-id 
      (unwrap! (as-max-len? (append current-windows window-id) u5) ERR_INVALID_TIMEFRAME))
    (var-set next-window-id (+ window-id u1))
    (ok window-id)
  )
)

(define-public (close-availability-window (window-id uint))
  (let
    (
      (window-data (unwrap! (map-get? availability-windows window-id) ERR_WINDOW_NOT_FOUND))
      (donor-id (get donor-id window-data))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get wallet donor)) ERR_UNAUTHORIZED)
    (map-set availability-windows window-id (merge window-data { active: false }))
    (ok true)
  )
)

(define-read-only (get-available-windows-count)
  (- (var-get next-window-id) u1)
)


(define-read-only (is-window-available-for-timeframe (window-id uint) (organ (string-ascii 20)) (needed-by uint))
  (match (map-get? availability-windows window-id)
    window-data (and
      (get active window-data)
      (is-eq (get organ window-data) organ)
      (<= (get available-from window-data) needed-by)
      (>= (get available-until window-data) needed-by)
    )
    false
  )
)

(define-read-only (get-availability-window (window-id uint))
  (map-get? availability-windows window-id)
)

(define-read-only (get-donor-availability-windows (donor-id uint))
  (map-get? donor-windows donor-id)
)


(define-map organ-revocations
  uint
  {
    donor-id: uint,
    organ: (string-ascii 20),
    requested-block: uint,
    executable-block: uint,
    executed: bool,
    revoked-by: principal
  }
)

(define-map donor-revocations
  uint
  (list 10 uint)
)

(define-public (request-organ-revocation (organ (string-ascii 20)))
  (let
    (
      (donor-id (unwrap! (map-get? donor-by-wallet tx-sender) ERR_NOT_REGISTERED))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
      (revocation-id (var-get next-revocation-id))
      (current-revocations (default-to (list) (map-get? donor-revocations donor-id)))
      (executable-block (+ stacks-block-height REVOCATION_COOLING_PERIOD))
    )
    (asserts! (get active donor) ERR_NOT_REGISTERED)
    (asserts! (is-valid-organ organ) ERR_INVALID_ORGAN)
    (asserts! (is-some (index-of (get organs donor) organ)) ERR_ORGAN_NOT_REGISTERED)
    (map-set organ-revocations revocation-id {
      donor-id: donor-id,
      organ: organ,
      requested-block: stacks-block-height,
      executable-block: executable-block,
      executed: false,
      revoked-by: tx-sender
    })
    (map-set donor-revocations donor-id 
      (unwrap! (as-max-len? (append current-revocations revocation-id) u10) ERR_INVALID_ORGAN))
    (var-set next-revocation-id (+ revocation-id u1))
    (ok revocation-id)
  )
)

(define-public (execute-organ-revocation (revocation-id uint))
  (let
    (
      (revocation (unwrap! (map-get? organ-revocations revocation-id) ERR_REVOCATION_NOT_FOUND))
      (donor-id (get donor-id revocation))
      (donor (unwrap! (map-get? donors donor-id) ERR_NOT_FOUND))
      (organ-to-remove (get organ revocation))
      (updated-organs (filter-organ (get organs donor) organ-to-remove))
    )
    (asserts! (is-eq tx-sender (get revoked-by revocation)) ERR_UNAUTHORIZED)
    (asserts! (not (get executed revocation)) ERR_ALREADY_MATCHED)
    (asserts! (>= stacks-block-height (get executable-block revocation)) ERR_COOLING_PERIOD_ACTIVE)
    (map-set donors donor-id (merge donor { organs: updated-organs }))
    (map-set organ-revocations revocation-id (merge revocation { executed: true }))
    (ok true)
  )
)

(define-read-only (filter-organ (organs (list 10 (string-ascii 20))) (organ-to-remove (string-ascii 20)))
  (filter is-not-target-organ organs)
)

(define-read-only (is-not-target-organ (organ (string-ascii 20)))
  true
)

(define-read-only (get-revocation (revocation-id uint))
  (map-get? organ-revocations revocation-id)
)

(define-read-only (get-donor-revocations (donor-id uint))
  (map-get? donor-revocations donor-id)
)


(define-map donor-statistics
  uint
  {
    total-matches: uint,
    total-organs-donated: uint,
    total-confirmed-donations: uint,
    first-donation-block: uint,
    last-donation-block: uint,
    impact-score: uint
  }
)

(define-public (update-donor-statistics (donor-id uint) (match-id uint) (confirmed bool))
  (let
    (
      (current-stats (default-to {
        total-matches: u0,
        total-organs-donated: u0,
        total-confirmed-donations: u0,
        first-donation-block: u0,
        last-donation-block: u0,
        impact-score: u0
      } (map-get? donor-statistics donor-id)))
      (is-first-donation (is-eq (get total-matches current-stats) u0))
      (new-confirmed (if confirmed (+ (get total-confirmed-donations current-stats) u1) (get total-confirmed-donations current-stats)))
      (new-matches (+ (get total-matches current-stats) u1))
      (new-organs (+ (get total-organs-donated current-stats) u1))
      (new-impact (+ (* new-confirmed u10) (* new-matches u5)))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set donor-statistics donor-id {
      total-matches: new-matches,
      total-organs-donated: new-organs,
      total-confirmed-donations: new-confirmed,
      first-donation-block: (if is-first-donation stacks-block-height (get first-donation-block current-stats)),
      last-donation-block: stacks-block-height,
      impact-score: new-impact
    })
    (ok true)
  )
)

(define-read-only (get-donor-statistics (donor-id uint))
  (map-get? donor-statistics donor-id)
)

(define-read-only (get-donor-impact-score (donor-id uint))
  (match (map-get? donor-statistics donor-id)
    stats (some (get impact-score stats))
    none
  )
)

(define-read-only (get-total-confirmed-donations)
  (get-aggregated-stat u1)
)

(define-read-only (get-aggregated-stat (stat-type uint))
  u0
)

(define-read-only (has-donor-saved-lives (donor-id uint))
  (match (map-get? donor-statistics donor-id)
    stats (> (get total-confirmed-donations stats) u0)
    false
  )
)

(define-read-only (get-donor-activity-span (donor-id uint))
  (match (map-get? donor-statistics donor-id)
    stats (if (> (get total-matches stats) u0)
      (some (- (get last-donation-block stats) (get first-donation-block stats)))
      none
    )
    none
  )
)
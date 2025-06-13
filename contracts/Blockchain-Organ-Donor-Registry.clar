(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_REGISTERED (err u101))
(define-constant ERR_NOT_REGISTERED (err u102))
(define-constant ERR_INVALID_ORGAN (err u103))
(define-constant ERR_INVALID_BLOOD_TYPE (err u104))
(define-constant ERR_INVALID_PRIORITY (err u105))
(define-constant ERR_ALREADY_MATCHED (err u106))
(define-constant ERR_NOT_FOUND (err u107))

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

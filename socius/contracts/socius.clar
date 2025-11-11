;; Decentralized Social Media Platform
;; A censorship-resistant social platform with core features

;; ===== DATA STRUCTURES =====

;; User profiles
(define-map user-profile-registry
  { user-principal-id: (string-ascii 64) }
  {
    principal: principal,
    username: (string-utf8 32),
    display-name: (string-utf8 64),
    bio: (string-utf8 256),
    avatar-url: (optional (string-utf8 256)),
    created-at: uint,
    follower-count: uint,
    following-count: uint,
    post-count: uint,
    verification-level: uint,
    moderation-status: (string-ascii 16),
    tip-enabled: bool,
    total-tips-received: uint
  }
)

;; User follows
(define-map follow-relationship-registry
  { follower-principal-id: (string-ascii 64), following-principal-id: (string-ascii 64) }
  { created-at: uint }
)

;; Content posts
(define-map content-post-registry
  { content-post-id: uint }
  {
    post-author: (string-ascii 64),
    content-hash: (buff 32),
    content: (string-utf8 1024),
    created-at: uint,
    parent-post-id: (optional uint),
    like-count: uint,
    reply-count: uint,
    visibility: (string-ascii 16),
    is-premium: bool,
    monetization-enabled: bool,
    tips-received: uint,
    moderation-status: (string-ascii 16)
  }
)

;; Post interactions
(define-map post-interaction-registry
  { content-post-id: uint, user-principal-id: (string-ascii 64) }
  {
    liked: bool,
    bookmarked: bool,
    interacted-at: uint
  }
)

;; Notifications
(define-map notification-log-registry
  { notification-id: uint }
  {
    recipient-principal-id: (string-ascii 64),
    sender-principal-id: (optional (string-ascii 64)),
    notification-type: (string-ascii 16),
    related-post-id: (optional uint),
    created-at: uint,
    read: bool,
    content: (string-utf8 256)
  }
)

;; ===== VARIABLES =====

(define-data-var next-post-id uint u1)
(define-data-var next-notification-id uint u1)
(define-data-var platform-fee-rate uint u200) ;; 2%
(define-data-var fee-collector-address principal tx-sender)
(define-data-var maximum-content-length uint u1024)
(define-data-var minimum-tip-amount uint u1000000) ;; 1 STX minimum

;; ===== CONSTANTS =====

;; <CHANGE> Renamed error constants to consistent error-* format
(define-constant error-not-found (err u404))
(define-constant error-access-denied (err u401))
(define-constant error-invalid-params (err u400))
(define-constant error-already-exists (err u409))
(define-constant error-denied (err u403))
(define-constant error-insufficient-balance (err u402))
(define-constant error-invalid-amount (err u422))

(define-constant maximum-username-length u32)
(define-constant minimum-username-length u3)
(define-constant maximum-user-id-length u64)
(define-constant minimum-user-id-length u3)
(define-constant maximum-bio-length u256)
(define-constant maximum-display-name-length u64)
(define-constant maximum-notification-content-length u256)

;; ===== VALIDATION FUNCTIONS =====

;; <CHANGE> Renamed parameter user-id to user-principal-id
(define-private (validate-user-id (user-principal-id (string-ascii 64)))
  (and 
    (>= (len user-principal-id) minimum-user-id-length) 
    (<= (len user-principal-id) maximum-user-id-length)
    (> (len user-principal-id) u0)
  )
)

;; <CHANGE> Updated constants to use new naming format
(define-private (validate-username (username (string-utf8 32)))
  (and 
    (>= (len username) minimum-username-length) 
    (<= (len username) maximum-username-length)
    (> (len username) u0)
  )
)

(define-private (validate-display-name (display-name (string-utf8 64)))
  (and 
    (> (len display-name) u0)
    (<= (len display-name) maximum-display-name-length)
  )
)

(define-private (validate-bio (bio (string-utf8 256)))
  (<= (len bio) maximum-bio-length)
)

(define-private (validate-visibility (visibility (string-ascii 16)))
  (or (is-eq visibility "public")
      (or (is-eq visibility "followers")
          (is-eq visibility "private")))
)

(define-private (validate-moderation-status (status (string-ascii 16)))
  (or (is-eq status "active")
      (or (is-eq status "suspended")
          (or (is-eq status "banned")
              (is-eq status "pending"))))
)

(define-private (check-active (user-profile (tuple (principal principal) (username (string-utf8 32)) (display-name (string-utf8 64)) (bio (string-utf8 256)) (avatar-url (optional (string-utf8 256))) (created-at uint) (follower-count uint) (following-count uint) (post-count uint) (verification-level uint) (moderation-status (string-ascii 16)) (tip-enabled bool) (total-tips-received uint))))
  (is-eq (get moderation-status user-profile) "active")
)

(define-private (validate-content (content (string-utf8 1024)))
  (and 
    (> (len content) u0)
    (<= (len content) (var-get maximum-content-length))
  )
)

(define-private (validate-tip-amount (amount uint))
  (and 
    (> amount u0)
    (>= amount (var-get minimum-tip-amount))
  )
)

(define-private (validate-notification-type (notification-type (string-ascii 16)))
  (or (is-eq notification-type "follow")
      (or (is-eq notification-type "like")
          (or (is-eq notification-type "reply")
              (or (is-eq notification-type "tip")
                  (is-eq notification-type "mention")))))
)

;; Helper function to safely create notification content
(define-private (format-notification (username (string-utf8 32)) (action (string-utf8 32)))
  (let ((base-msg (concat username action)))
    (if (<= (len base-msg) maximum-notification-content-length)
        base-msg
        (unwrap-panic (slice? base-msg u0 maximum-notification-content-length))
    )
  )
)

;; ===== CORE FUNCTIONS =====

;; Register a new user
;; <CHANGE> Renamed user-id parameter to user-principal-id
(define-public (new-user
                (user-principal-id (string-ascii 64))
                (username (string-utf8 32))
                (display-name (string-utf8 64))
                (bio (string-utf8 256))
                (avatar-url (optional (string-utf8 256))))
  (begin
    ;; Comprehensive input validation
    (asserts! (validate-user-id user-principal-id) error-invalid-params)
    (asserts! (validate-username username) error-invalid-params)
    (asserts! (validate-display-name display-name) error-invalid-params)
    (asserts! (validate-bio bio) error-invalid-params)
    (asserts! (is-none (map-get? user-profile-registry { user-principal-id: user-principal-id })) error-already-exists)
    
    ;; Validate avatar URL if provided
    (match avatar-url
      url (asserts! (<= (len url) u256) error-invalid-params)
      true
    )
    
    ;; Create user profile
    (map-set user-profile-registry
      { user-principal-id: user-principal-id }
      {
        principal: tx-sender,
        username: username,
        display-name: display-name,
        bio: bio,
        avatar-url: avatar-url,
        created-at: block-height,
        follower-count: u0,
        following-count: u0,
        post-count: u0,
        verification-level: u0,
        moderation-status: "active",
        tip-enabled: true,
        total-tips-received: u0
      }
    )
    
    (ok user-principal-id)
  )
)

;; Update user profile
;; <CHANGE> Renamed user-id to user-principal-id
(define-public (edit-profile
                (user-principal-id (string-ascii 64))
                (display-name (string-utf8 64))
                (bio (string-utf8 256))
                (avatar-url (optional (string-utf8 256))))
  (let ((profile (unwrap! (map-get? user-profile-registry { user-principal-id: user-principal-id }) error-not-found)))
    ;; Authorization and validation checks
    (asserts! (is-eq tx-sender (get principal profile)) error-access-denied)
    (asserts! (check-active profile) error-denied)
    (asserts! (validate-display-name display-name) error-invalid-params)
    (asserts! (validate-bio bio) error-invalid-params)
    
    ;; Validate avatar URL if provided
    (match avatar-url
      url (asserts! (<= (len url) u256) error-invalid-params)
      true
    )
    
    (map-set user-profile-registry
      { user-principal-id: user-principal-id }
      (merge profile { 
        display-name: display-name,
        bio: bio,
        avatar-url: avatar-url
      })
    )
    
    (ok true)
  )
)

;; Follow another user
;; <CHANGE> Renamed follower-id to follower-principal-id, following-id to following-principal-id
(define-public (add-follow
                (follower-principal-id (string-ascii 64))
                (following-principal-id (string-ascii 64)))
  (let ((follower-profile (unwrap! (map-get? user-profile-registry { user-principal-id: follower-principal-id }) error-not-found))
        (following-profile (unwrap! (map-get? user-profile-registry { user-principal-id: following-principal-id }) error-not-found)))
    
    ;; Enhanced validation and authorization
    (asserts! (is-eq tx-sender (get principal follower-profile)) error-access-denied)
    (asserts! (not (is-eq follower-principal-id following-principal-id)) error-invalid-params)
    (asserts! (check-active follower-profile) error-denied)
    (asserts! (check-active following-profile) error-denied)
    (asserts! (is-none (map-get? follow-relationship-registry { follower-principal-id: follower-principal-id, following-principal-id: following-principal-id })) error-already-exists)
    
    ;; Create follow relationship
    (map-set follow-relationship-registry
      { follower-principal-id: follower-principal-id, following-principal-id: following-principal-id }
      { created-at: block-height }
    )
    
    ;; Update counts
    (map-set user-profile-registry
      { user-principal-id: following-principal-id }
      (merge following-profile { follower-count: (+ (get follower-count following-profile) u1) })
    )
    
    (map-set user-profile-registry
      { user-principal-id: follower-principal-id }
      (merge follower-profile { following-count: (+ (get following-count follower-profile) u1) })
    )
    
    ;; Create notification with proper string handling
    (try! (emit-notification 
          following-principal-id 
          (some follower-principal-id)
          "follow" 
          none 
          (format-notification (get username follower-profile) u" followed you")))
    
    (ok true)
  )
)

;; Unfollow a user
;; <CHANGE> Renamed follower-id to follower-principal-id, following-id to following-principal-id
(define-public (remove-follow
                (follower-principal-id (string-ascii 64))
                (following-principal-id (string-ascii 64)))
  (let ((follower-profile (unwrap! (map-get? user-profile-registry { user-principal-id: follower-principal-id }) error-not-found))
        (following-profile (unwrap! (map-get? user-profile-registry { user-principal-id: following-principal-id }) error-not-found)))
    
    (asserts! (is-eq tx-sender (get principal follower-profile)) error-access-denied)
    (asserts! (not (is-eq follower-principal-id following-principal-id)) error-invalid-params)
    (asserts! (is-some (map-get? follow-relationship-registry { follower-principal-id: follower-principal-id, following-principal-id: following-principal-id })) error-not-found)
    
    ;; Remove follow relationship
    (map-delete follow-relationship-registry { follower-principal-id: follower-principal-id, following-principal-id: following-principal-id })
    
    ;; Update counts with underflow protection
    (map-set user-profile-registry
      { user-principal-id: following-principal-id }
      (merge following-profile { 
        follower-count: (if (> (get follower-count following-profile) u0)
                           (- (get follower-count following-profile) u1)
                           u0)
      })
    )
    
    (map-set user-profile-registry
      { user-principal-id: follower-principal-id }
      (merge follower-profile { 
        following-count: (if (> (get following-count follower-profile) u0)
                            (- (get following-count follower-profile) u1)
                            u0)
      })
    )
    
    (ok true)
  )
)

;; Create a new post
;; <CHANGE> Renamed author-id to author-principal-id, post-id to content-post-id
(define-public (new-post
                (author-principal-id (string-ascii 64))
                (content (string-utf8 1024))
                (parent-post-id (optional uint))
                (visibility (string-ascii 16))
                (is-premium bool)
                (monetization-enabled bool))
  (let ((user-profile (unwrap! (map-get? user-profile-registry { user-principal-id: author-principal-id }) error-not-found))
        (content-hash (sha256 (unwrap-panic (to-consensus-buff? content))))
        (content-post-id (var-get next-post-id)))
    
    ;; Comprehensive validation
    (asserts! (is-eq tx-sender (get principal user-profile)) error-access-denied)
    (asserts! (check-active user-profile) error-denied)
    (asserts! (validate-content content) error-invalid-params)
    (asserts! (validate-visibility visibility) error-invalid-params)
    
    ;; Validate parent post if provided
    (match parent-post-id
      parent-id (let ((parent-post (unwrap! (map-get? content-post-registry { content-post-id: parent-id }) error-not-found)))
                  (asserts! (is-eq (get moderation-status parent-post) "active") error-denied)
                  
                  ;; Update parent post reply count
                  (map-set content-post-registry
                    { content-post-id: parent-id }
                    (merge parent-post { reply-count: (+ (get reply-count parent-post) u1) })
                  )
                  
                  ;; Notify parent post author if different from current user
                  (if (not (is-eq (get post-author parent-post) author-principal-id))
                      (begin
                        (try! (emit-notification 
                              (get post-author parent-post) 
                              (some author-principal-id)
                              "reply" 
                              (some parent-id) 
                              (format-notification (get username user-profile) u" replied to your post")))
                        true)
                      true)
                )
      true
    )
    
    ;; Create the post
    (map-set content-post-registry
      { content-post-id: content-post-id }
      {
        post-author: author-principal-id,
        content-hash: content-hash,
        content: content,
        created-at: block-height,
        parent-post-id: parent-post-id,
        like-count: u0,
        reply-count: u0,
        visibility: visibility,
        is-premium: is-premium,
        monetization-enabled: monetization-enabled,
        tips-received: u0,
        moderation-status: "active"
      }
    )
    
    ;; Update user's post count
    (map-set user-profile-registry
      { user-principal-id: author-principal-id }
      (merge user-profile { post-count: (+ (get post-count user-profile) u1) })
    )
    
    ;; Increment post ID counter
    (var-set next-post-id (+ content-post-id u1))
    
    (ok content-post-id)
  )
)

;; Like a post
;; <CHANGE> Renamed user-id to user-principal-id, post-id to content-post-id
(define-public (add-like
                (user-principal-id (string-ascii 64))
                (content-post-id uint))
  (let ((user-profile (unwrap! (map-get? user-profile-registry { user-principal-id: user-principal-id }) error-not-found))
        (post (unwrap! (map-get? content-post-registry { content-post-id: content-post-id }) error-not-found))
        (interaction (map-get? post-interaction-registry { content-post-id: content-post-id, user-principal-id: user-principal-id })))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) error-access-denied)
    (asserts! (check-active user-profile) error-denied)
    (asserts! (is-eq (get moderation-status post) "active") error-denied)
    (asserts! (not (is-eq (get post-author post) user-principal-id)) error-invalid-params) ;; Can't like own post
    
    ;; Handle interaction
    (match interaction
      existing-interaction 
        (begin
          (asserts! (not (get liked existing-interaction)) error-already-exists)
          (map-set post-interaction-registry
            { content-post-id: content-post-id, user-principal-id: user-principal-id }
            (merge existing-interaction { liked: true, interacted-at: block-height })
          )
        )
      (map-set post-interaction-registry
        { content-post-id: content-post-id, user-principal-id: user-principal-id }
        { liked: true, bookmarked: false, interacted-at: block-height }
      )
    )
    
    ;; Update post like count
    (map-set content-post-registry
      { content-post-id: content-post-id }
      (merge post { like-count: (+ (get like-count post) u1) })
    )
    
    ;; Create notification for post author
    (try! (emit-notification 
          (get post-author post) 
          (some user-principal-id)
          "like" 
          (some content-post-id) 
          (format-notification (get username user-profile) u" liked your post")))
    
    (ok true)
  )
)

;; Unlike a post
;; <CHANGE> Renamed user-id to user-principal-id, post-id to content-post-id
(define-public (remove-like
                (user-principal-id (string-ascii 64))
                (content-post-id uint))
  (let ((user-profile (unwrap! (map-get? user-profile-registry { user-principal-id: user-principal-id }) error-not-found))
        (post (unwrap! (map-get? content-post-registry { content-post-id: content-post-id }) error-not-found))
        (interaction (unwrap! (map-get? post-interaction-registry { content-post-id: content-post-id, user-principal-id: user-principal-id }) error-not-found)))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) error-access-denied)
    (asserts! (get liked interaction) error-invalid-params)
    
    ;; Update interaction
    (map-set post-interaction-registry
      { content-post-id: content-post-id, user-principal-id: user-principal-id }
      (merge interaction { liked: false, interacted-at: block-height })
    )
    
    ;; Update post like count with underflow protection
    (map-set content-post-registry
      { content-post-id: content-post-id }
      (merge post { 
        like-count: (if (> (get like-count post) u0)
                       (- (get like-count post) u1)
                       u0)
      })
    )
    
    (ok true)
  )
)

;; Send a tip for content
;; <CHANGE> Renamed tipper-id to tipper-principal-id, recipient-id to recipient-principal-id, post-id to content-post-id
(define-public (transfer-tip
                (tipper-principal-id (string-ascii 64))
                (recipient-principal-id (string-ascii 64))
                (content-post-id (optional uint))
                (amount uint))
  (let ((tipper-profile (unwrap! (map-get? user-profile-registry { user-principal-id: tipper-principal-id }) error-not-found))
        (recipient-profile (unwrap! (map-get? user-profile-registry { user-principal-id: recipient-principal-id }) error-not-found)))
    
    ;; Enhanced tip validation
    (asserts! (is-eq tx-sender (get principal tipper-profile)) error-access-denied)
    (asserts! (check-active tipper-profile) error-denied)
    (asserts! (check-active recipient-profile) error-denied)
    (asserts! (get tip-enabled recipient-profile) error-denied)
    (asserts! (not (is-eq tipper-principal-id recipient-principal-id)) error-invalid-params)
    (asserts! (validate-tip-amount amount) error-invalid-amount)
    
    ;; Check if sender has sufficient balance
    (asserts! (>= (stx-get-balance tx-sender) amount) error-insufficient-balance)
    
    ;; Validate post if provided
    (match content-post-id
      pid (let ((post (unwrap! (map-get? content-post-registry { content-post-id: pid }) error-not-found)))
            (asserts! (is-eq (get post-author post) recipient-principal-id) error-invalid-params)
            (asserts! (get monetization-enabled post) error-denied)
            (asserts! (is-eq (get moderation-status post) "active") error-denied)
            
            ;; Update post tips
            (map-set content-post-registry
              { content-post-id: pid }
              (merge post { tips-received: (+ (get tips-received post) amount) })
            )
          )
      true
    )
    
    ;; Process payment with proper fee calculation
    (let ((platform-fee (/ (* amount (var-get platform-fee-rate)) u10000))
          (recipient-amount (- amount platform-fee)))
      
      (asserts! (> recipient-amount u0) error-invalid-amount)
      
      ;; Transfer tip to contract first
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
      
      ;; Transfer platform fee
      (if (> platform-fee u0)
          (as-contract (try! (stx-transfer? platform-fee tx-sender (var-get fee-collector-address))))
          true)
      
      ;; Transfer recipient amount
      (as-contract (try! (stx-transfer? recipient-amount tx-sender (get principal recipient-profile))))
      
      ;; Update recipient's total tips
      (map-set user-profile-registry
        { user-principal-id: recipient-principal-id }
        (merge recipient-profile { total-tips-received: (+ (get total-tips-received recipient-profile) amount) })
      )
      
      ;; Create notification
      (try! (emit-notification 
            recipient-principal-id 
            (some tipper-principal-id)
            "tip" 
            content-post-id 
            (format-notification (get username tipper-profile) u" sent you a tip")))
      
      (ok recipient-amount)
    )
  )
)

;; Mark notification as read
;; <CHANGE> Renamed user-id to user-principal-id
(define-public (read-notification
                (user-principal-id (string-ascii 64))
                (notification-id uint))
  (let ((user-profile (unwrap! (map-get? user-profile-registry { user-principal-id: user-principal-id }) error-not-found))
        (notification (unwrap! (map-get? notification-log-registry { notification-id: notification-id }) error-not-found)))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) error-access-denied)
    (asserts! (is-eq (get recipient-principal-id notification) user-principal-id) error-access-denied)
    
    (map-set notification-log-registry
      { notification-id: notification-id }
      (merge notification { read: true })
    )
    
    (ok true)
  )
)

;; Create a notification
;; <CHANGE> Renamed recipient to recipient-principal-id, sender to sender-principal-id
(define-private (emit-notification
                (recipient-principal-id (string-ascii 64))
                (sender-principal-id (optional (string-ascii 64)))
                (notification-type (string-ascii 16))
                (related-post-id (optional uint))
                (content (string-utf8 256)))
  (let ((notification-id (var-get next-notification-id)))
    
    ;; Validate inputs
    (asserts! (validate-notification-type notification-type) error-invalid-params)
    (asserts! (<= (len content) maximum-notification-content-length) error-invalid-params)
    
    (map-set notification-log-registry
      { notification-id: notification-id }
      {
        recipient-principal-id: recipient-principal-id,
        sender-principal-id: sender-principal-id,
        notification-type: notification-type,
        related-post-id: related-post-id,
        created-at: block-height,
        read: false,
        content: content
      }
    )
    
    (var-set next-notification-id (+ notification-id u1))
    (ok notification-id)
  )
)

;; ===== ADMIN FUNCTIONS =====

(define-public (set-fee-rate (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get fee-collector-address)) error-access-denied)
    (asserts! (<= new-fee u1000) error-invalid-params) ;; Max 10%
    (var-set platform-fee-rate new-fee)
    (ok true)
  )
)

(define-public (set-min-tip (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get fee-collector-address)) error-access-denied)
    (asserts! (> new-amount u0) error-invalid-params)
    (var-set minimum-tip-amount new-amount)
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

;; <CHANGE> Renamed user-id to user-principal-id
(define-read-only (fetch-profile (user-principal-id (string-ascii 64)))
  (ok (unwrap! (map-get? user-profile-registry { user-principal-id: user-principal-id }) error-not-found))
)

;; <CHANGE> Renamed post-id to content-post-id
(define-read-only (fetch-post (content-post-id uint))
  (ok (unwrap! (map-get? content-post-registry { content-post-id: content-post-id }) error-not-found))
)

;; <CHANGE> Renamed follower-id to follower-principal-id, following-id to following-principal-id
(define-read-only (check-following (follower-principal-id (string-ascii 64)) (following-principal-id (string-ascii 64)))
  (is-some (map-get? follow-relationship-registry { follower-principal-id: follower-principal-id, following-principal-id: following-principal-id }))
)

;; <CHANGE> Renamed user-id to user-principal-id, post-id to content-post-id
(define-read-only (fetch-interaction (user-principal-id (string-ascii 64)) (content-post-id uint))
  (ok (default-to 
        { liked: false, bookmarked: false, interacted-at: u0 }
        (map-get? post-interaction-registry { content-post-id: content-post-id, user-principal-id: user-principal-id })
      ))
)

(define-read-only (fetch-notification (notification-id uint))
  (ok (unwrap! (map-get? notification-log-registry { notification-id: notification-id }) error-not-found))
)

(define-read-only (fetch-post-counter)
  (var-get next-post-id)
)

(define-read-only (fetch-notification-counter)
  (var-get next-notification-id)
)

(define-read-only (fetch-fee-rate)
  (var-get platform-fee-rate)
)

(define-read-only (fetch-min-tip)
  (var-get minimum-tip-amount)
)

(define-read-only (fetch-balance)
  (stx-get-balance (as-contract tx-sender))
)
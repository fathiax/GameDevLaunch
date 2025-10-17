;; GameDevLaunch Smart Contract - Indie Game Development Funding

;; Define game development status
(define-constant STATUS-IN-DEVELOPMENT u1)
(define-constant STATUS-RELEASED u2)
(define-constant STATUS-CANCELLED u3)
(define-constant STATUS-ABANDONED u4)

;; Error constants
(define-constant ERR_GAME_NOT_FOUND (err u300))
(define-constant ERR_GAME_FULLY_FUNDED (err u301))
(define-constant ERR_GAME_CANCELLED (err u302))
(define-constant ERR_NOT_DEVELOPER (err u303))
(define-constant ERR_CHECKPOINTS_INCOMPLETE (err u304))
(define-constant ERR_INVALID_BUDGET (err u305))
(define-constant ERR_INVALID_CHECKPOINTS (err u306))
(define-constant ERR_INVALID_PLEDGE (err u307))
(define-constant ERR_INVALID_GAME_ID (err u308))
(define-constant ERR_INVALID_STATUS (err u309))
(define-constant ERR_GAME_ABANDONED (err u310))
(define-constant ERR_INVALID_TIMELINE (err u311))

(define-map game-projects 
    uint 
    {
        lead-developer: principal, 
        funding-budget: uint, 
        pledges-total: uint, 
        dev-checkpoints: uint, 
        checkpoints-achieved: uint,
        status: uint,
        cancelled: bool,
        cutoff-date: uint
    })

(define-map backer-pledges 
    {
        game-id: uint, 
        backer: principal
    } 
    uint)

(define-data-var game-counter uint u0)

;; Helper functions for validation
(define-private (is-valid-budget (budget uint))
    (> budget u0))

(define-private (is-valid-checkpoints (checkpoints uint))
    (and (> checkpoints u0) (<= checkpoints u10)))

(define-private (is-valid-timeline (timeline uint))
    (and 
        (> timeline u0)
        (<= timeline u52560)
    ))

(define-private (is-valid-game-id (game-id uint))
    (< game-id (var-get game-counter)))

(define-private (is-in-development (game uint))
    (let ((game-data (unwrap! (map-get? game-projects game) false)))
        (is-eq (get status game-data) STATUS-IN-DEVELOPMENT)))

(define-private (is-abandoned (game uint))
    (let ((game-data (unwrap! (map-get? game-projects game) false)))
        (and (is-eq (get status game-data) STATUS-IN-DEVELOPMENT)
             (>= block-height (get cutoff-date game-data)))))

(define-public (launch-game-project (funding-budget uint) (dev-checkpoints uint) (timeline uint))
    (begin
        (asserts! (is-valid-budget funding-budget) ERR_INVALID_BUDGET)
        (asserts! (is-valid-checkpoints dev-checkpoints) ERR_INVALID_CHECKPOINTS)
        (asserts! (is-valid-timeline timeline) ERR_INVALID_TIMELINE)
        (let ((id (var-get game-counter)))
            (map-set game-projects id {
                lead-developer: tx-sender, 
                funding-budget: funding-budget, 
                pledges-total: u0, 
                dev-checkpoints: dev-checkpoints, 
                checkpoints-achieved: u0,
                status: STATUS-IN-DEVELOPMENT,
                cancelled: false,
                cutoff-date: (+ block-height timeline)
            })
            (var-set game-counter (+ id u1))
            (ok id)
        )
    )
)

(define-public (pledge-to-game (game-id uint) (pledge uint))
    (begin
        (asserts! (is-valid-game-id game-id) ERR_INVALID_GAME_ID)
        (asserts! (> pledge u0) ERR_INVALID_PLEDGE)
        (asserts! (is-in-development game-id) ERR_INVALID_STATUS)
        (asserts! (not (is-abandoned game-id)) ERR_GAME_ABANDONED)
        (let ((game (unwrap! (map-get? game-projects game-id) ERR_GAME_NOT_FOUND)))
            (let ((pledges-total (get pledges-total game)))
                (if (< pledges-total (get funding-budget game))
                    (let ((new-pledges (+ pledges-total pledge)))
                        (begin
                            (try! (stx-transfer? pledge tx-sender (get lead-developer game)))
                            (map-set game-projects game-id (merge game {pledges-total: new-pledges}))
                            (map-set backer-pledges {game-id: game-id, backer: tx-sender} pledge)
                            (ok true)
                        ))
                    (ok false)
                )
            )
        )
    )
)

(define-public (achieve-checkpoint (game-id uint))
    (begin
        (asserts! (is-valid-game-id game-id) ERR_INVALID_GAME_ID)
        (asserts! (is-in-development game-id) ERR_INVALID_STATUS)
        (asserts! (not (is-abandoned game-id)) ERR_GAME_ABANDONED)
        (let ((game (unwrap! (map-get? game-projects game-id) ERR_GAME_NOT_FOUND)))
            (asserts! (is-eq tx-sender (get lead-developer game)) ERR_NOT_DEVELOPER)
            (let ((checkpoints-achieved (get checkpoints-achieved game))
                  (dev-checkpoints (get dev-checkpoints game)))
                (if (< checkpoints-achieved dev-checkpoints)
                    (let ((new-checkpoints (+ checkpoints-achieved u1)))
                        (map-set game-projects game-id 
                            (merge game {
                                checkpoints-achieved: new-checkpoints,
                                status: (if (is-eq new-checkpoints dev-checkpoints) 
                                            STATUS-RELEASED 
                                            STATUS-IN-DEVELOPMENT)
                            }))
                        (ok true))
                    ERR_CHECKPOINTS_INCOMPLETE
                )
            )
        )
    )
)

(define-public (release-dev-funds (game-id uint))
    (begin
        (asserts! (is-valid-game-id game-id) ERR_INVALID_GAME_ID)
        (asserts! (not (is-abandoned game-id)) ERR_GAME_ABANDONED)
        (let ((game (unwrap! (map-get? game-projects game-id) ERR_GAME_NOT_FOUND)))
            (asserts! (is-eq tx-sender (get lead-developer game)) ERR_NOT_DEVELOPER)
            (asserts! (is-eq (get status game) STATUS-RELEASED) ERR_CHECKPOINTS_INCOMPLETE)
            (let ((checkpoints-achieved (get checkpoints-achieved game))
                  (funding-budget (get funding-budget game))
                  (pledges-total (get pledges-total game)))
                (if (>= pledges-total funding-budget)
                    (begin
                        (try! (stx-transfer? 
                            (* (/ checkpoints-achieved (get dev-checkpoints game)) pledges-total) 
                            (get lead-developer game) 
                            tx-sender))
                        (ok true))
                    (ok false)
                )
            )
        )
    )
)

(define-private (process-backer-refund (game-id uint))
    (let ((game (unwrap! (map-get? game-projects game-id) ERR_GAME_NOT_FOUND)))
        (if (or (< (get checkpoints-achieved game) (get dev-checkpoints game))
                (is-abandoned game-id))
            (let ((pledge (unwrap! (map-get? backer-pledges {game-id: game-id, backer: tx-sender}) ERR_GAME_CANCELLED)))
                (begin
                    (try! (stx-transfer? pledge (get lead-developer game) tx-sender))
                    (map-set game-projects game-id 
                        (merge game {
                            status: STATUS-CANCELLED,
                            cancelled: true
                        }))
                    (ok true))
            )
            (ok false)
        )
    )
)

(define-public (claim-pledge-refund (game-id uint))
    (begin
        (asserts! (is-valid-game-id game-id) ERR_INVALID_GAME_ID)
        (let ((game (unwrap! (map-get? game-projects game-id) ERR_GAME_NOT_FOUND)))
            (if (is-eq (get status game) STATUS-IN-DEVELOPMENT)
                (process-backer-refund game-id)
                ERR_INVALID_STATUS
            )
        )
    )
)
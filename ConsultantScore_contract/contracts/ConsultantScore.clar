;; title: ConsultantScore
;; version: 1.0.0
;; summary: Consultant reputation oracle measuring project success rates, client satisfaction, and industry expertise
;; description: A decentralized reputation system for consultants that tracks portfolio-backed scoring with time-decay updates

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_SCORE (err u103))
(define-constant ERR_INVALID_PARAMS (err u104))
(define-constant ERR_NOT_CLIENT (err u105))
(define-constant ERR_ALREADY_RATED (err u106))

;; Score bounds (0-100 scale)
(define-constant MIN_SCORE u0)
(define-constant MAX_SCORE u100)

;; Time decay parameters (blocks)
(define-constant DECAY_PERIOD u144) ;; ~1 day in blocks (assuming 10 min blocks)
(define-constant DECAY_RATE u1) ;; Decay rate per period (in basis points, 1 = 0.01%)

;; data vars
(define-data-var next-project-id uint u1)
(define-data-var platform-fee uint u25) ;; 0.25% in basis points

;; data maps

;; Consultant profiles
(define-map consultants
    principal
    {
        total-projects: uint,
        successful-projects: uint,
        total-satisfaction-score: uint,
        rating-count: uint,
        expertise-areas: (list 10 (string-ascii 50)),
        registration-block: uint,
        active: bool
    }
)

;; Project records
(define-map projects
    uint
    {
        consultant: principal,
        client: principal,
        success: bool,
        satisfaction-score: uint,
        completion-block: uint,
        industry: (string-ascii 50),
        project-value: uint,
        verified: bool
    }
)

;; Client ratings to prevent duplicate ratings
(define-map client-ratings
    { project-id: uint, client: principal }
    bool
)

;; Industry expertise verification
(define-map expertise-verifications
    { consultant: principal, industry: (string-ascii 50) }
    {
        verified: bool,
        verifier: principal,
        verification-block: uint
    }
)

;; Portfolio items for consultants
(define-map portfolio-items
    { consultant: principal, item-id: uint }
    {
        description: (string-ascii 256),
        industry: (string-ascii 50),
        completion-block: uint,
        evidence-hash: (optional (buff 32))
    }
)

(define-map consultant-portfolio-count
    principal
    uint
)

;; Authorized verifiers for expertise
(define-map authorized-verifiers
    principal
    bool
)

;; read only functions

;; Get consultant profile
(define-read-only (get-consultant (consultant principal))
    (ok (map-get? consultants consultant))
)

;; Get project details
(define-read-only (get-project (project-id uint))
    (ok (map-get? projects project-id))
)

;; Calculate overall consultant score with time decay
(define-read-only (get-consultant-score (consultant principal))
    (match (map-get? consultants consultant)
        profile
        (let
            (
                (success-rate (calculate-success-rate
                    (get total-projects profile)
                    (get successful-projects profile)))
                (avg-satisfaction (calculate-average-satisfaction
                    (get total-satisfaction-score profile)
                    (get rating-count profile)))
                (time-decay-factor (calculate-time-decay (get registration-block profile)))
                (portfolio-bonus (calculate-portfolio-bonus consultant))
            )
            (ok {
                success-rate: success-rate,
                avg-satisfaction: avg-satisfaction,
                overall-score: (calculate-overall-score success-rate avg-satisfaction portfolio-bonus time-decay-factor),
                total-projects: (get total-projects profile),
                portfolio-bonus: portfolio-bonus,
                decay-factor: time-decay-factor
            })
        )
        ERR_NOT_FOUND
    )
)

;; Calculate success rate (0-100)
(define-read-only (calculate-success-rate (total uint) (successful uint))
    (if (is-eq total u0)
        u0
        (/ (* successful u100) total)
    )
)

;; Calculate average satisfaction (0-100)
(define-read-only (calculate-average-satisfaction (total-score uint) (count uint))
    (if (is-eq count u0)
        u0
        (/ total-score count)
    )
)

;; Calculate time decay factor (returns percentage 0-100)
(define-read-only (calculate-time-decay (registration-block uint))
    (let
        (
            (blocks-elapsed (- stacks-block-height registration-block))
            (decay-periods (/ blocks-elapsed DECAY_PERIOD))
            (total-decay (* decay-periods DECAY_RATE))
            (decay-factor (if (>= total-decay u100)
                u0
                (- u100 total-decay)))
        )
        ;; Ensure minimum of 50% even with maximum decay
        (if (< decay-factor u50) u50 decay-factor)
    )
)

;; Calculate portfolio bonus (0-20 points)
(define-read-only (calculate-portfolio-bonus (consultant principal))
    (let
        (
            (portfolio-count (default-to u0 (map-get? consultant-portfolio-count consultant)))
        )
        ;; Each portfolio item adds 2 points, max 20 points
        (if (> portfolio-count u10)
            u20
            (* portfolio-count u2)
        )
    )
)

;; Calculate overall score (0-100)
(define-read-only (calculate-overall-score (success-rate uint) (avg-satisfaction uint) (portfolio-bonus uint) (decay-factor uint))
    (let
        (
            ;; Weighted scoring: 40% success rate, 40% satisfaction, 20% portfolio
            (base-score (+
                (/ (* success-rate u40) u100)
                (/ (* avg-satisfaction u40) u100)
                portfolio-bonus
            ))
            ;; Apply time decay
            (decayed-score (/ (* base-score decay-factor) u100))
        )
        (if (> decayed-score MAX_SCORE)
            MAX_SCORE
            decayed-score
        )
    )
)

;; Check if principal is authorized verifier
(define-read-only (is-authorized-verifier (verifier principal))
    (default-to false (map-get? authorized-verifiers verifier))
)

;; Get expertise verification status
(define-read-only (get-expertise-verification (consultant principal) (industry (string-ascii 50)))
    (ok (map-get? expertise-verifications { consultant: consultant, industry: industry }))
)

;; Get portfolio item
(define-read-only (get-portfolio-item (consultant principal) (item-id uint))
    (ok (map-get? portfolio-items { consultant: consultant, item-id: item-id }))
)

;; public functions

;; Register as a consultant
(define-public (register-consultant (expertise-areas (list 10 (string-ascii 50))))
    (let
        (
            (consultant tx-sender)
        )
        (asserts! (is-none (map-get? consultants consultant)) ERR_ALREADY_EXISTS)
        (ok (map-set consultants consultant {
            total-projects: u0,
            successful-projects: u0,
            total-satisfaction-score: u0,
            rating-count: u0,
            expertise-areas: expertise-areas,
            registration-block: stacks-block-height,
            active: true
        }))
    )
)

;; Add a project (can be called by consultant or client)
(define-public (add-project
    (consultant principal)
    (client principal)
    (industry (string-ascii 50))
    (project-value uint))
    (let
        (
            (project-id (var-get next-project-id))
        )
        (asserts! (is-some (map-get? consultants consultant)) ERR_NOT_FOUND)
        (asserts! (> project-value u0) ERR_INVALID_PARAMS)

        (map-set projects project-id {
            consultant: consultant,
            client: client,
            success: false,
            satisfaction-score: u0,
            completion-block: u0,
            industry: industry,
            project-value: project-value,
            verified: false
        })

        (var-set next-project-id (+ project-id u1))
        (ok project-id)
    )
)

;; Complete and rate a project (only client can call)
(define-public (complete-project
    (project-id uint)
    (success bool)
    (satisfaction-score uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_NOT_FOUND))
            (consultant (get consultant project))
            (client (get client project))
            (consultant-profile (unwrap! (map-get? consultants consultant) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender client) ERR_NOT_CLIENT)
        (asserts! (not (get verified project)) ERR_ALREADY_RATED)
        (asserts! (and (>= satisfaction-score MIN_SCORE) (<= satisfaction-score MAX_SCORE)) ERR_INVALID_SCORE)

        ;; Update project
        (map-set projects project-id (merge project {
            success: success,
            satisfaction-score: satisfaction-score,
            completion-block: stacks-block-height,
            verified: true
        }))

        ;; Update consultant profile
        (map-set consultants consultant {
            total-projects: (+ (get total-projects consultant-profile) u1),
            successful-projects: (if success
                (+ (get successful-projects consultant-profile) u1)
                (get successful-projects consultant-profile)),
            total-satisfaction-score: (+ (get total-satisfaction-score consultant-profile) satisfaction-score),
            rating-count: (+ (get rating-count consultant-profile) u1),
            expertise-areas: (get expertise-areas consultant-profile),
            registration-block: (get registration-block consultant-profile),
            active: (get active consultant-profile)
        })

        ;; Mark as rated
        (map-set client-ratings { project-id: project-id, client: client } true)

        (ok true)
    )
)

;; Add portfolio item
(define-public (add-portfolio-item
    (description (string-ascii 256))
    (industry (string-ascii 50))
    (evidence-hash (optional (buff 32))))
    (let
        (
            (consultant tx-sender)
            (current-count (default-to u0 (map-get? consultant-portfolio-count consultant)))
            (item-id (+ current-count u1))
        )
        (asserts! (is-some (map-get? consultants consultant)) ERR_NOT_FOUND)

        (map-set portfolio-items
            { consultant: consultant, item-id: item-id }
            {
                description: description,
                industry: industry,
                completion-block: stacks-block-height,
                evidence-hash: evidence-hash
            }
        )

        (map-set consultant-portfolio-count consultant item-id)
        (ok item-id)
    )
)

;; Verify expertise (only authorized verifiers)
(define-public (verify-expertise
    (consultant principal)
    (industry (string-ascii 50)))
    (let
        (
            (verifier tx-sender)
        )
        (asserts! (is-authorized-verifier verifier) ERR_UNAUTHORIZED)
        (asserts! (is-some (map-get? consultants consultant)) ERR_NOT_FOUND)

        (ok (map-set expertise-verifications
            { consultant: consultant, industry: industry }
            {
                verified: true,
                verifier: verifier,
                verification-block: stacks-block-height
            }
        ))
    )
)

;; Update consultant active status
(define-public (update-active-status (active bool))
    (let
        (
            (consultant tx-sender)
            (profile (unwrap! (map-get? consultants consultant) ERR_NOT_FOUND))
        )
        (ok (map-set consultants consultant (merge profile { active: active })))
    )
)

;; Admin functions

;; Add authorized verifier (only contract owner)
(define-public (add-authorized-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (ok (map-set authorized-verifiers verifier true))
    )
)

;; Remove authorized verifier (only contract owner)
(define-public (remove-authorized-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (ok (map-set authorized-verifiers verifier false))
    )
)

;; Update platform fee (only contract owner)
(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u1000) ERR_INVALID_PARAMS) ;; Max 10%
        (ok (var-set platform-fee new-fee))
    )
)

;; Initialize contract with owner as first verifier
(begin
    (map-set authorized-verifiers CONTRACT_OWNER true)
)

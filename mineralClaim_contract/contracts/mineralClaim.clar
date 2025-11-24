;; title: mineralClaim
;; version: 1.0.0
;; summary: Tokenizes mining and mineral extraction rights as tradable assets
;; description: This contract manages mineral extraction rights as NFTs with oracle-based
;;              regulatory permit validation to ensure on-chain ownership claims are legally valid

;; traits
;; SIP-009 NFT trait for standard compatibility
(impl-trait .sip009-nft-trait.nft-trait)

;; token definitions
;; Define the mineral claim NFT
(define-non-fungible-token mineral-claim uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-unauthorized-oracle (err u103))
(define-constant err-invalid-permit (err u104))
(define-constant err-permit-expired (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-transfer (err u107))
(define-constant err-permit-revoked (err u108))

;; data vars
(define-data-var last-token-id uint u0)
(define-data-var authorized-oracle principal contract-owner)

;; data maps
;; Store mineral claim details
(define-map mineral-claims
    uint
    {
        owner: principal,
        location: (string-ascii 256),
        mineral-type: (string-ascii 64),
        area-hectares: uint,
        permit-id: (string-ascii 128),
        permit-expiry: uint,
        permit-valid: bool,
        created-at: uint,
        last-validated: uint
    }
)

;; Track permit validation status
(define-map permit-validation
    (string-ascii 128)  ;; permit-id
    {
        is-valid: bool,
        validated-by: principal,
        validated-at: uint,
        revoked: bool
    }
)

;; Track claim history for auditing
(define-map claim-history
    {claim-id: uint, sequence: uint}
    {
        action: (string-ascii 32),
        from: (optional principal),
        to: (optional principal),
        timestamp: uint
    }
)

;; Counter for history entries per claim
(define-map claim-history-count
    uint
    uint
)

;; public functions

;; Set the authorized oracle (only contract owner)
(define-public (set-oracle (new-oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set authorized-oracle new-oracle))
    )
)

;; Create a new mineral claim (requires valid permit)
(define-public (create-claim
    (location (string-ascii 256))
    (mineral-type (string-ascii 64))
    (area-hectares uint)
    (permit-id (string-ascii 128))
    (permit-expiry uint))
    (let
        (
            (token-id (+ (var-get last-token-id) u1))
            (current-height stacks-block-height)
        )
        ;; Validate permit hasn't expired
        (asserts! (> permit-expiry current-height) err-permit-expired)

        ;; Check if permit already exists and is not revoked
        (match (map-get? permit-validation permit-id)
            existing-permit
                (begin
                    (asserts! (not (get revoked existing-permit)) err-permit-revoked)
                    (asserts! (get is-valid existing-permit) err-invalid-permit)
                )
            true ;; New permit, will be validated by oracle
        )

        ;; Mint the NFT
        (try! (nft-mint? mineral-claim token-id tx-sender))

        ;; Store claim details
        (map-set mineral-claims token-id {
            owner: tx-sender,
            location: location,
            mineral-type: mineral-type,
            area-hectares: area-hectares,
            permit-id: permit-id,
            permit-expiry: permit-expiry,
            permit-valid: false, ;; Will be validated by oracle
            created-at: current-height,
            last-validated: u0
        })

        ;; Initialize history
        (map-set claim-history-count token-id u0)
        (unwrap-panic (add-history-entry token-id "created" none (some tx-sender)))

        ;; Update last token ID
        (var-set last-token-id token-id)
        (ok token-id)
    )
)

;; Oracle validates a permit
(define-public (validate-permit (permit-id (string-ascii 128)) (is-valid bool))
    (let
        (
            (current-height stacks-block-height)
        )
        ;; Only authorized oracle can validate
        (asserts! (is-eq tx-sender (var-get authorized-oracle)) err-unauthorized-oracle)

        ;; Record validation
        (map-set permit-validation permit-id {
            is-valid: is-valid,
            validated-by: tx-sender,
            validated-at: current-height,
            revoked: false
        })

        ;; Update all claims with this permit
        (ok true)
    )
)

;; Update claim permit validity based on oracle validation
(define-public (update-claim-validity (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? mineral-claims claim-id) err-token-not-found))
            (permit-id (get permit-id claim))
            (permit-status (unwrap! (map-get? permit-validation permit-id) err-invalid-permit))
            (current-height stacks-block-height)
        )
        ;; Check if permit is still valid and not expired
        (asserts! (not (get revoked permit-status)) err-permit-revoked)
        (asserts! (> (get permit-expiry claim) current-height) err-permit-expired)

        ;; Update claim validity
        (map-set mineral-claims claim-id
            (merge claim {
                permit-valid: (get is-valid permit-status),
                last-validated: current-height
            })
        )
        (ok true)
    )
)

;; Revoke a permit (oracle only)
(define-public (revoke-permit (permit-id (string-ascii 128)))
    (let
        (
            (permit-status (unwrap! (map-get? permit-validation permit-id) err-invalid-permit))
        )
        ;; Only authorized oracle can revoke
        (asserts! (is-eq tx-sender (var-get authorized-oracle)) err-unauthorized-oracle)

        ;; Mark permit as revoked
        (map-set permit-validation permit-id
            (merge permit-status {revoked: true})
        )
        (ok true)
    )
)

;; Transfer mineral claim (only if permit is valid)
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (let
        (
            (claim (unwrap! (map-get? mineral-claims token-id) err-token-not-found))
        )
        ;; Verify ownership
        (asserts! (is-eq sender tx-sender) err-not-token-owner)

        ;; Verify permit is valid before transfer
        (asserts! (get permit-valid claim) err-invalid-permit)
        (asserts! (> (get permit-expiry claim) stacks-block-height) err-permit-expired)

        ;; Execute transfer
        (try! (nft-transfer? mineral-claim token-id sender recipient))

        ;; Update claim owner
        (map-set mineral-claims token-id
            (merge claim {owner: recipient})
        )

        ;; Record transfer in history
        (unwrap-panic (add-history-entry token-id "transferred" (some sender) (some recipient)))

        (ok true)
    )
)

;; SIP-009 required functions
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

(define-read-only (get-token-uri (token-id uint))
    (ok none)
)

(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? mineral-claim token-id))
)

;; read only functions

;; Get claim details
(define-read-only (get-claim-details (claim-id uint))
    (map-get? mineral-claims claim-id)
)

;; Get permit validation status
(define-read-only (get-permit-status (permit-id (string-ascii 128)))
    (map-get? permit-validation permit-id)
)

;; Check if a claim is currently valid
(define-read-only (is-claim-valid (claim-id uint))
    (match (map-get? mineral-claims claim-id)
        claim
            (let
                (
                    (permit-status (map-get? permit-validation (get permit-id claim)))
                )
                (and
                    (get permit-valid claim)
                    (> (get permit-expiry claim) stacks-block-height)
                    (match permit-status
                        status (not (get revoked status))
                        false
                    )
                )
            )
        false
    )
)

;; Get the authorized oracle
(define-read-only (get-authorized-oracle)
    (var-get authorized-oracle)
)

;; Get claim history entry
(define-read-only (get-history-entry (claim-id uint) (sequence uint))
    (map-get? claim-history {claim-id: claim-id, sequence: sequence})
)

;; Get total history entries for a claim
(define-read-only (get-history-count (claim-id uint))
    (default-to u0 (map-get? claim-history-count claim-id))
)

;; private functions

;; Add a history entry for a claim
(define-private (add-history-entry
    (claim-id uint)
    (action (string-ascii 32))
    (from (optional principal))
    (to (optional principal)))
    (let
        (
            (current-count (default-to u0 (map-get? claim-history-count claim-id)))
            (new-count (+ current-count u1))
            (current-height stacks-block-height)
        )
        (map-set claim-history
            {claim-id: claim-id, sequence: new-count}
            {
                action: action,
                from: from,
                to: to,
                timestamp: current-height
            }
        )
        (map-set claim-history-count claim-id new-count)
        (ok true)
    )
)

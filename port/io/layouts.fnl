;; layouts.fnl -- Where the original keeps what in its records. See `record.fnl` for the kinds.
;;
;; Most names come from the databases, whose files name their own fields.

(local attributes              ; one byte each, from 1 to 20
       [[:aggression 0xEA] [:big-occasion 0xEB] [:character 0xEC] [:consistency 0xEE]
        [:creativity 0xEF] [:determination 0xF0] [:dirtiness 0xF1] [:dribbling 0xF2]
        [:flair 0xF3] [:heading 0xF4] [:influence 0xF5] [:injury-proneness 0xF6]
        [:adaptability 0xF7] [:off-the-ball 0xF8] [:pace 0xF9] [:passing 0xFA]
        [:positioning 0xFB] [:set-pieces 0xFC] [:shooting 0xFD] [:stamina 0xFE]
        [:strength 0xFF] [:tackling 0x100] [:technique 0x101]])

(local player
       [[:nation :link 0x8]
        [:caps :u8 0xA]
        [:goals :u8 0xC]
        [:club :link 0xF]
        [:manager :link 0x11]          ; himself, if he is a manager too
        [:settled :i8 0x13]            ; of 100: how much he has played with his team
        [:born :date 0x14]
        [:goalkeeper :pair 0x17 0]     ; how well he plays there: 0 not at all, 1 or 2
        [:sweeper :pair 0x17 2]
        [:defender :pair 0x17 4]
        [:anchor :pair 0x17 6]
        [:midfielder :pair 0x18 0]
        [:support :pair 0x18 2]
        [:attacker :pair 0x18 4]
        [:right-sided :pair 0x18 6]
        [:left-sided :pair 0x19 0]
        [:central :pair 0x19 2]
        [:ability :i16 0x1A]
        [:potential :i16 0x1C]
        [:reputation :i16 0x1E]
        [:usual-level :i16 0x20]       ; what he mostly shows of his ability
        [:marked :flag 0x28]           ; with a star, on the page of his team
        [:wage :f64 0x44]              ; for a week
        [:joined :date 0x4C]
        [:contract-ends :date 0x4F]
        [:contract-over :flag 0x5C]    ; he may go without a fee
        [:transfer-status :u8 0x8A]    ; 1 for sale, 2 wants to go, 3 can be borrowed
        [:work-permit :flag 0x8C]
        [:loan-club :link 0xBF]        ; where he plays on loan, with this flag:
        [:on-loan :flag 0xC2]
        [:fitness :i8 0xC5]            ; of 100, and the next of 10000
        [:condition :i16 0xC6]
        [:days-injured :i16 0xCB]
        [:morale :i8 0xED]
        [:games :i8 0x102]             ; this season, for his club
        [:season-goals :i8 0x103]
        [:assists :i8 0x104]
        [:rating-sum :i16 0x105]
        [:best-man :i8 0x107]          ; in how many games
        [:discipline :i8 0x10A]        ; points
        [:league-games :i8 0x10B]      ; the same without the cups
        [:league-goals :i8 0x10C]
        [:league-assists :i8 0x10D]
        [:league-rating-sum :i16 0x10E]
        [:cup-games :i8 0x114]         ; and only in them
        [:cup-goals :i8 0x115]
        [:cup-assists :i8 0x116]
        [:cup-rating-sum :i16 0x117]
        [:national-games :i8 0x11C]    ; this season, for his country
        [:national-goals :i8 0x11D]
        [:national-assists :i8 0x11E]
        [:national-rating-sum :i16 0x11F]
        [:national-best-man :i8 0x121]
        [:form :i8 0x138]
        [:national-form :i8 0x139]
        [:unavailable :flag 0x162]     ; for the team that is being chosen
        [:match-shirt :i8 0x163]       ; the number that he has in the match, or 0
        [:aging :u8 0x166]])           ; a number of his own, which says how early he ages

(each [_ [name offset] (ipairs attributes)] (table.insert player [name :u8 offset]))

(local club                            ; nations are clubs too
       [[:nation :nation 0x1C]
        [:region :i16 0x1E]
        [:developed :i16 0x20]
        [:x :u8 0x22]                  ; on the map
        [:y :u8 0x23]
        [:in-european-union :flag 0x24]
        [:manager :link 0x25]
        [:home-text-color :i16 0x34]
        [:home-color :i16 0x36]
        [:away-text-color :i16 0x38]
        [:away-color :i16 0x3A]
        [:reputation :u8 0x3C]
        [:blend :u8 0x3D]
        [:extra-reputation :i8 0x3E]   ; added to it, and mostly 0
        [:league-standard :u8 0x3F]
        [:formation :u8 0x40]
        [:style :u8 0x41]
        [:reserve-team :flag 0x44]
        [:capacity :i32 0x45]
        [:seats :i32 0x49]
        [:following :i16 0x4D]
        [:under-21-team :flag 0x4F]
        [:cash :f64 0x57]
        [:division :short-link 0x67]   ; a competition
        [:last-division :short-link 0x68]
        [:last-position :u8 0x69]
        [:reserves :link 0x51]
        [:european-points :i32 0x81]   ; a fifth of those of the five years before
        [:matches-played :i8 0xD8]     ; this season
        [:squad :links 0xDA {:count 35 :step 2}]
        [:squad-size :u8 0x120]
        [:squad-quality :u8 0x122]     ; worked out from its players
        [:shirts :links 0x125 {:count 16 :step 4}]    ; who wears each number
        [:places :numbers 0x127 {:count 16 :step 4 :kind :u8}]     ; and where on the pitch he is
        [:runs :numbers 0x128 {:count 16 :step 4 :kind :u8}]       ; and where he runs to
        [:current-formation :u8 0x165] ; the one last chosen, from 0
        [:current-style :u8 0x166]     ; from 1
        ;; The number on the shirt of whoever does this:
        [:captain :u8 0x167]
        [:captain-chosen :flag 0x168]
        [:corners :i16 0x169]
        [:penalties :i16 0x16B]
        [:next-penalties :numbers 0x16D {:count 4 :step 2 :kind :i16}]     ; the four after him
        [:free-kicks :i16 0x175]
        [:match-phase :choice 0x177 [:none :before :during]]       ; of today's match
        [:shortlist :links 0x179 {:count 16 :step 5}]      ; players that it may want
        ;; Its scouts: how good each is, and a number that makes his mistakes his own.
        [:scout-skills :numbers 0x1C9 {:count 5 :step 2 :kind :u8}]
        [:scout-whims :numbers 0x1CA {:count 5 :step 2 :kind :u8}]
        [:transfer-record :f64 0x596]
        [:whim :u8 0x5B9]])            ; a number of its own, which some habits depend on

(local manager
       [[:nation :link 0x8]
        [:favorite-club :link 0xA]
        [:club :link 0xC]
        [:national-team :link 0xE]
        [:player :link 0x14]           ; himself, if he still plays
        [:years-in-game :u8 0x16]
        [:human :short-link 0x17]      ; the person who plays as this manager
        [:reputation :u8 0x18]
        [:motivation :u8 0x1A]
        [:judgement :u8 0x1B]
        [:formation :u8 0x1D]
        [:style :u8 0x1E]])

(local competition
       [[:substitutes :u8 0x40]        ; how many sit on the bench
        [:most-substitutions :i8 0x41]
        [:foreigners :u8 0x42]])       ; how many a team may have; 16 is any number

(local transfer
       [[:date :date 0x1]
        [:player :link 0x4]
        [:from :link 0x6]
        [:to :link 0x8]
        [:kind :choice 0xA [0 1 2 :loan :free 5 :player-manager]]      ; the others have a fee
        [:fee :f64 0xB]
        [:by-tribunal :flag 0x13]      ; whether that set the fee
        [:with-player :flag 0x14]])    ; whether one was given in exchange

(local live-match                      ; the one that is played or shown
       [[:competition :short-link 0x0]
        [:home :link 0x2]
        [:away :link 0x4]
        [:home-importance :i8 0x23]    ; of the match for each team, from 1 to 20
        [:away-importance :i8 0x24]
        [:home-text-color :i16 0x2F]
        [:home-color :i16 0x31]
        [:away-text-color :i16 0x33]
        [:away-color :i16 0x35]
        [:home-substitutions :i8 0x6A1]
        [:away-substitutions :i8 0x6A2]
        [:home-replaced :i8 0x6A3]     ; how many went off for a substitute
        [:away-replaced :i8 0x6A4]
        [:home-sent-off :i8 0x6A5]
        [:away-sent-off :i8 0x6A6]
        [:best-shirt :u8 0x748]        ; the man of the match, and his team
        [:best-team :link 0x74D]])

(local match-player                    ; whoever wears one number in a match
       [[:status :choice 0x8 [:bench :replaced :carried-off :sent-off :injured :playing :came-on]]
        [:minute-on :u8 0x9]
        [:minute-off :u8 0xA]
        [:yellow-cards :u8 0xC]
        [:red-card :u8 0xD]
        [:rating :u8 0x24]
        [:goals :u8 0x30]])

(local human [[:on-holiday :flag 0x11FA]])      ; the computer leads the team meanwhile

(local name                            ; a name that players, managers, clubs or places have
       [[:kind :u8 0x4]                ; 3 first names, 4 second names
        [:owner :link 0x5]             ; the nation it is from
        [:uses :i16 0xB]])

{: player : club : manager : competition : transfer : live-match : match-player : human : name}

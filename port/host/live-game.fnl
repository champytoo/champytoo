;; live-game.fnl -- Read the game in progress out of the original's memory, as `sim/` knows it.

(local layout (require :host.layout))
(local layouts (require :io.layouts))
(local memory (require :host.memory))
(local record (require :io.record))
(local text (require :io.text))

;; Where a list is, and how many it has: a number, or where that number is. `:texts` are the places
;; in a record of the addresses of its texts.
(local lists {:clubs {:start 0x585260 :size 0x5BA :count-at 0xA3AF6A :fields layouts.club
                      :texts {:short-name 0 :long-name 4 :english-short-name 8
                              :english-long-name 12 :nationality 16}}
              :managers {:start 0x1EFDB0 :size 0x27 :count-at 0xA3AF30 :fields layouts.manager
                         :texts {:first-name 0 :second-name 4}}
              :humans {:start 0x18BBC8 :size 0x11FB :count-at 0xA4495A :fields layouts.human
                       :texts {}}
              :players {:start 0x1F3DE0 :size 0x168 :count-at 0xA3AF32 :fields layouts.player
                        :texts {:first-name 0 :second-name 4}}
              :competitions {:start 0x172D08 :size 0x7D4 :count-at 0xA3AF2C
                             :fields layouts.competition
                             :texts {:code 0 :short-name 8 :name 12}}})
(local transfers {:start 0xF9850 :size 0x15 :count-at 0xA3AF26 :fields layouts.transfer
                  :texts {}})
(local club-order 0x1E8EC0)
(local ways-out [0xA3AF48 0xA3AF5C])       ; the stand-ins that released players go to
(local stand-ins [0xA3AF38 0xA3AF40 0xA3AF42 0xA3AF48 0xA3AF5C])

;; For each country, its name, whether it is played, where the numbers of its national teams are,
;; and where those of its divisions are.
(local countries [{:name :england :played 0xA448FB :nations [0xA3AF70 0xA3AF64 0xA3AF6E 0xA3AF66]
                   :divisions [0xA44943 0xA4492B 0xA4492C 0xA4492D]}        ; England
                  {:name :scotland :played 0xA448FC :nations [0xA3AF74]
                   :divisions [0xA4493C 0xA4493E 0xA44942 0xA44940]}        ; Scotland
                  {:name :germany :played 0xA448FE :nations [0xA3AF6C]
                   :divisions [0xA44931 0xA44932]}
                  {:name :france :played 0xA448FF :nations [0xA3AF68]
                   :divisions [0xA4492E 0xA4492F]}
                  {:name :italy :played 0xA448FD :nations [0xA3AF4E]
                   :divisions [0xA44917 0xA44918]}
                  {:name :spain :played 0xA44900 :nations [0xA3AF72]
                   :divisions [0xA44920 0xA44922]}
                  {:name :netherlands :played 0xA44901 :nations [0xA3AF62]
                   :divisions [0xA44913 0xA44914]}
                  {:name :belgium :played 0xA44902 :nations [0xA3AF60]
                   :divisions [0xA4490E 0xA4490F]}
                  {:name :portugal :played 0xA44903 :nations [0xA3AF58]
                   :divisions [0xA4490A 0xA4490C]}])
(local offered-club 0xA3AF76)
(local weekday 0xA44970)
(local century 1900)
(local weekdays [:Sun :Mon :Tue :Wed :Thu :Fri :Sat])
(local today {:day 0xA4496C :month 0xA4496E :year 0xA4496F})
(local last-turn {:day 0xA4496B :month 0xA44969 :year 0xA4496D})   ; when the player last went on
(local season 0xA44975)
(local seasons-begun 0xA44978)
(local setting-up 0xA44965)
;; Countries that some rules name, and the kinds of friendly match.
(local named-nations {:england 0xA3AF70 :scotland 0xA3AF74 :portugal 0xA3AF58 :jamaica 0xA3AF44
                      :mozambique 0xA3AF52 :angola 0xA3AF54 :brazil 0xA3AF5A})
(local friendlies [0xA44944 0xA4494D])
(local home-friendlies {:england 0xA44934 :scotland 0xA44933 :germany 0xA44936 :france 0xA4491B
                        :italy 0xA4491F :spain 0xA44924 :netherlands 0xA4491D :belgium 0xA44906
                        :portugal 0xA44904})

(fn read-byte [guest address]
  "The byte at a listing address."
  (. guest.bytes (+ address layout.slide)))

(fn read-link [guest address]
  "The place in its list of the record whose number is at a listing address; nil for none."
  (let [number (memory.read-i16 guest (+ address layout.slide))]
    (when (<= 0 number) (+ number 1))))

(fn read-item [guest {: start : size : fields : texts} number]
  "The record at a place of a list."
  (let [at (+ start layout.slide (* (- number 1) size))
        item (record.read fields (memory.read-string guest at size))]
    (each [name offset (pairs texts)]
      (let [place (memory.read-u32 guest (+ at offset))]
        (set (. item name) (text.decode (memory.read-text guest place)))))
    item))

(fn count-items [guest {: count-at}]
  "How many records a list has."
  (if (= count-at lists.humans.count-at) (read-byte guest count-at)
      (memory.read-i16 guest (+ count-at layout.slide))))

(fn read-list [guest list]
  "The records of a list."
  (fcollect [i 1 (count-items guest list)] (read-item guest list i)))

(fn read-when-needed [guest list]
  "A list so long that each record is read the first time that it is asked for."
  (setmetatable {} {:__index (fn [items ?number]
                               (when ?number
                                 (let [item (read-item guest list ?number)]
                                   (rawset items ?number item)
                                   item)))}))

(fn read-countries [guest]
  "The countries that can have leagues, with their national teams and divisions."
  (collect [_ {: name : played : nations : divisions} (ipairs countries)]
    (values name {:played? (not= 0 (read-byte guest played))
                  :nations (icollect [_ address (ipairs nations)] (read-link guest address))
                  :divisions (icollect [_ address (ipairs divisions)]
                               (+ 1 (read-byte guest address)))})))

(fn read-date [guest places]
  "A date, or nil before the game has begun."
  (when (not= 0 (read-byte guest places.day))
    (collect [name address (pairs places)] (values name (read-byte guest address)))))

(fn read-today [guest]
  "Today's date, or nil before the game has begun."
  (let [?date (read-date guest today)]
    (when ?date (set ?date.weekday (. weekdays (read-byte guest weekday))))
    ?date))

(fn read-friendlies [guest countries]
  "The competitions that are only friendly matches."
  (let [numbers (icollect [_ address (ipairs friendlies)] address)]
    (each [name address (pairs home-friendlies)]
      (when (. countries name :played?) (table.insert numbers address)))
    (collect [_ address (ipairs numbers)] (values (+ 1 (read-byte guest address)) true))))

(fn read-numbers-of [guest addresses]
  "A set of the records whose numbers are at some addresses."
  (collect [_ address (ipairs addresses)] (values (read-link guest address) true)))

(fn read-around [guest game]
  "Add to a game what is not in its lists."
  (set game.player-count (count-items guest lists.players))   ; others are made up for a while
  (set game.stand-ins (read-numbers-of guest stand-ins))
  (set game.ways-out (read-numbers-of guest ways-out))
  (set game.countries (read-countries guest))
  (set game.leagues (icollect [_ country (pairs game.countries)]
                      (when country.played? country)))
  (set game.nations (collect [name address (pairs named-nations)]
                      (values name (read-link guest address))))
  (set game.friendlies (read-friendlies guest game.countries))
  (set game.offered-club (read-link guest offered-club))
  (set game.today (read-today guest))
  (set game.last-turn (read-date guest last-turn))
  (set game.season (+ century (read-byte guest season)))
  (set game.seasons-begun (read-byte guest seasons-begun))
  (set game.setting-up? (not= 0 (read-byte guest setting-up)))
  game)

(fn read [guest]
  "The whole game, as far as it is known. Changing the tables does not change the original."
  (let [game (collect [name list (pairs lists)]
               (values name (if (= name :players) (read-when-needed guest list)
                                (read-list guest list))))]
    (set game.club-order (fcollect [i 0 (- (length game.clubs) 1)]
                           (read-link guest (+ club-order (* 2 i)))))
    (read-around guest game)))

(fn read-little [guest]
  "The same, but every record of a list is read when it is first asked for. So the lists have no
length, and nothing in them may change meanwhile."
  (read-around guest (collect [name list (pairs lists)]
                       (values name (read-when-needed guest list)))))

(fn read-transfers [guest]
  "Every transfer of the last twelve months, as they came."
  (read-list guest transfers))

(fn write [guest name number item]
  "Store a record that was changed in one of the lists; its texts cannot be."
  (let [{: start : size : fields} (. lists name)]
    (memory.write-string guest (+ start layout.slide (* (- number 1) size))
                         (record.write fields item))))

{: read : read-little : read-transfers : write}

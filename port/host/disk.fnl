;; disk.fnl -- The program's folder: the game's own files, under a second folder for what it writes.
;;
;; The game's folder is only ever read. A file opened for writing is copied to the other folder
;; first, and from then on that copy is the file.

(fn quote-for-shell [text]
  "`text` as one word of a shell command."
  (.. "'" (text:gsub "'" "'\\''") "'"))

(fn list-names [folder]
  "Map each file name in `folder`, in lower case, to how it is really spelled."
  (let [listing (io.popen (.. "ls -1A " (quote-for-shell folder)))
        names (collect [name (listing:lines)] (values (name:lower) name))]
    (listing:close)
    names))

(fn make-disk [game-folder written-folder]
  "The program's folder. Both folders must exist."
  {: game-folder : written-folder :names (list-names game-folder)})

(fn read-file [path]
  "The contents of the file at `path`, or nil."
  (let [file (io.open path :rb)]
    (when file
      (let [data (file:read "*a")]
        (file:close)
        data))))

(fn write-file [path data]
  "Make `data` the contents of the file at `path`."
  (let [file (assert (io.open path :wb))]
    (file:write data)
    (file:close)))

(fn exists? [path]
  "Is there a file at `path`?"
  (let [file (io.open path :rb)]
    (when file (file:close))
    (not= nil file)))

(fn get-name [dos-path]
  "The file's name in lower case: the program has one folder, so its drive and folders are dropped."
  (: (dos-path:match "[^\\/:]*$") :lower))

(fn get-written-path [disk dos-path]
  "Where the program's own version of the file is, or would be."
  (.. disk.written-folder "/" (get-name dos-path)))

(fn find-path [disk dos-path]
  "The file the program gets when it reads `dos-path`, or nil."
  (let [written (get-written-path disk dos-path)
        ?name (. disk.names (get-name dos-path))]
    (if (exists? written) written
        ?name (.. disk.game-folder "/" ?name))))

(fn open-file [disk dos-path mode]
  "Open a file to `:read`, `:change` or `:create` it; nil if it is not there."
  (let [written (get-written-path disk dos-path)
        ?path (find-path disk dos-path)]
    (when (and (= mode :change) ?path (not= ?path written))
      (write-file written (read-file ?path)))
    (let [path (case mode :read ?path :change (when ?path written) :create written)
          file (when path (io.open path (case mode :read :rb :change :r+b :create :w+b)))]
      (when file
        (file:setvbuf :no)
        {: file :name dos-path : mode}))))

(fn delete-file [disk dos-path]
  "Delete the program's own version of a file; true if there was one."
  (not= nil (os.remove (get-written-path disk dos-path))))

{: make-disk
 : exists?
 : list-names
 : read-file
 : write-file
 : get-name
 : find-path
 : open-file
 : delete-file}

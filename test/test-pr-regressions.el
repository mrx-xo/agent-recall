;;; test-pr-regressions.el --- GitHub contribution regressions -*- lexical-binding: t; -*-

;;; Commentary:
;; Exercise header boundaries and index/search synchronization with real files.

;;; Code:

(require 'ert)
(require 'agent-recall)

(defmacro agent-recall-test--with-index (&rest body)
  "Run BODY with an isolated index and temporary transcript directory."
  (declare (indent 0))
  `(let* ((root (file-truename (make-temp-file "agent-recall-pr-" t)))
          (agent-recall-index-file (expand-file-name "index.el" root))
          (agent-recall--index (make-hash-table :test 'equal))
          (agent-recall--index-loaded-p t)
          (agent-recall--symlink-dir nil))
     (unwind-protect (progn ,@body)
       (delete-directory root t))))

(ert-deftest test-session-title-does-not-replace-conversation-text ()
  (dolist (fixture '((".md" . "# Transcript\n\n---\n\n## User\n**Title:** quoted example\n")
                     (".org" . "#+TITLE: Transcript\n\n* User\n#+PROPERTY: Session_Title quoted example\n")))
    (agent-recall-test--with-index
      (let ((file (expand-file-name (concat "chat" (car fixture)) root)))
        (with-temp-file file (insert (cdr fixture)))
        (should-not (agent-recall--read-session-title file))
        (agent-recall--write-session-title-to-file file "Actual title")
        (should (equal "Actual title" (agent-recall--read-session-title file)))
        (with-temp-buffer
          (insert-file-contents file)
          (should (search-forward "quoted example" nil t)))))))

(ert-deftest test-session-title-blank-first-line-is-no-op ()
  (dolist (title '(" " "\nsecond line" "\r\nsecond line"))
    (agent-recall-test--with-index
      (let ((file (expand-file-name "chat.md" root))
            (original "# Transcript\n\n---\n\n## User\nHello\n"))
        (with-temp-file file (insert original))
        (agent-recall--write-session-title-to-file file title)
        (with-temp-buffer
          (insert-file-contents file)
          (should (equal original (buffer-string))))))))

(ert-deftest test-session-title-org-without-title-keeps-first-property ()
  (agent-recall-test--with-index
    (let ((file (expand-file-name "chat.org" root)))
      (with-temp-file file
        (insert "#+PROPERTY: Session abc\n\n* User\nHello\n"))
      (agent-recall--write-session-title-to-file file "New title")
      (should (equal "abc" (agent-recall--org-read-property file "Session")))
      (should (equal "New title" (agent-recall--read-session-title file))))))

(ert-deftest test-session-title-long-header-round-trip ()
  (agent-recall-test--with-index
    (let ((file (expand-file-name "chat.md" root))
          (title (make-string 3100 ?a)))
      (with-temp-file file (insert "# Transcript\n\n---\n\n## User\nHello\n"))
      (agent-recall--write-session-title-to-file file title)
      (should (equal title (agent-recall--read-session-title file))))))

(ert-deftest test-session-id-does-not-truncate-invalid-token ()
  (agent-recall-test--with-index
    (let ((file (expand-file-name "chat.md" root)))
      (dolist (id '("ses_good-bad" "ses_" "12345678-1234-1234-1234-123456789abcEXTRA"))
        (with-temp-file file (insert "**Session ID:** " id "\n\n---\n"))
        (should-not (agent-recall--read-embedded-session-id file))))))

(ert-deftest test-session-id-does-not-truncate-at-read-limit ()
  (agent-recall-test--with-index
    (let ((file (expand-file-name "chat.md" root)))
      (with-temp-file file
        (insert (make-string 1474 ?x) "\n**Session ID:** ses_AbC1234567890\n\n---\n"))
      (let ((id (agent-recall--read-embedded-session-id file)))
        (should (or (null id) (equal id "ses_AbC1234567890")))))))

(ert-deftest test-session-id-ignores-conversation-examples ()
  (dolist (fixture '((".md" . "# Transcript\n\n---\n\n## User\n**Session ID:** ses_Example\n")
                     (".org" . "#+TITLE: Transcript\n\n* User\n#+PROPERTY: Session ses_Example\n")))
    (agent-recall-test--with-index
      (let ((file (expand-file-name (concat "chat" (car fixture)) root)))
        (with-temp-file file (insert (cdr fixture)))
        (should-not (agent-recall--read-embedded-session-id file))))))

(ert-deftest test-index-save-refreshes-search-projects ()
  (agent-recall-test--with-index
    (let* ((agent-recall-index-file (expand-file-name "state/project/index.el" root))
           (dir (expand-file-name "project/.agent-shell/transcripts" root))
           (file (expand-file-name "chat.md" dir))
           (alias (expand-file-name "state/project/search/project/chat.md" root)))
      (make-directory dir t)
      (with-temp-file file (insert "# Transcript\n\n## User\nsearchable\n"))
      (agent-recall--index-add file)
      (should (file-exists-p alias))
      ;; Following a search hit must update the original entry, not index
      ;; the generated directory as another transcript source (issue #27).
      (agent-recall--index-add alias "ses_updated")
      (agent-recall--index-load)
      (should (= 1 (hash-table-count agent-recall--index)))
      (should-not (gethash alias agent-recall--index))
      (should (equal dir (plist-get (gethash file agent-recall--index) :dir)))
      (should (equal "ses_updated" (plist-get (gethash file agent-recall--index) :session-id)))
      (agent-recall--ensure-symlink-dir)
      (should (equal file (file-truename alias)))
      (clrhash agent-recall--index)
      (agent-recall--index-save)
      (should-not (file-exists-p (expand-file-name "project/chat.md" agent-recall--symlink-dir))))))

(ert-deftest test-index-search-recovers-legacy-aliases ()
  "Saved aliases must not become link targets, even after a cycle exists."
  (dolist (cyclic '(nil t))
    (agent-recall-test--with-index
      (let* ((agent-recall-index-file (expand-file-name "state/project/index.el" root))
             (dir (expand-file-name "project/.agent-shell/transcripts" root))
             (file (expand-file-name "chat.org" dir))
             (link (expand-file-name "state/project/search/project" root))
             (alias (expand-file-name "chat.org" link)))
        (make-directory dir t)
        (with-temp-file file (insert "#+TITLE: Transcript\n\n* User\nsearchable\n"))
        (agent-recall--index-add file)
        (if cyclic
            (make-symbolic-link link link t)
          ;; A healthy alias is still recoverable without a real-path entry.
          (clrhash agent-recall--index))
        (puthash alias (list :dir link :project "project" :session-id "ses_legacy")
                 agent-recall--index)
        ;; Load a pre-fix index without calling the new writer first.
        (with-temp-file agent-recall-index-file
          (prin1 agent-recall--index (current-buffer)))
        (agent-recall--index-load)
        (dotimes (_ 2)
          (agent-recall--ensure-symlink-dir)
          (should (equal (list dir) (agent-recall--index-dirs)))
          (should (equal file (file-truename alias)))
          (should (= 1 (length (directory-files agent-recall--symlink-dir nil
                                               directory-files-no-dot-files-regexp)))))
        (should (equal "ses_legacy" (plist-get (gethash alias agent-recall--index) :session-id)))
        (with-temp-buffer
          (insert-file-contents alias)
          (should (search-forward "searchable" nil t)))))))

(ert-deftest test-index-search-excludes-generated-directories ()
  "Generated storage is not a source; similarly named siblings still are."
  (agent-recall-test--with-index
    (let* ((search (expand-file-name "search" root))
           (child (expand-file-name "nested" search))
           (source (expand-file-name "search-archive" root)))
      (dolist (dir (list search child source))
        (make-directory dir t)
        (let ((file (expand-file-name "chat.md" dir)))
          (with-temp-file file (insert "keep this transcript\n"))
          (puthash file (list :dir dir) agent-recall--index)))
      (agent-recall--ensure-symlink-dir)
      (should (equal (list source) (agent-recall--index-dirs)))
      (dolist (dir (list search child source))
        (should (file-exists-p (expand-file-name "chat.md" dir))))
      (let ((links (seq-filter #'file-symlink-p
                               (directory-files search t directory-files-no-dot-files-regexp))))
        (should (= 1 (length links)))
        (should (equal source (file-truename (car links))))))))

(ert-deftest test-index-save-preserves-existing-search-directory ()
  (agent-recall-test--with-index
    (let* ((search (expand-file-name "search" root))
           (keep (expand-file-name "keep.txt" search)))
      (make-directory search)
      (with-temp-file keep (insert "unrelated file"))
      (let ((inode (file-attribute-inode-number (file-attributes search))))
        (agent-recall--index-save)
        (should (file-exists-p keep))
        (should (equal inode (file-attribute-inode-number (file-attributes search))))))))

(ert-deftest test-session-title-event-refreshes-index-and-picker ()
  (agent-recall-test--with-index
    (let* ((dir (expand-file-name "project/.agent-shell/transcripts" root))
           (file (expand-file-name "2026-10-27-10-00-00.md" dir))
           (agent-recall-capture-functions nil)
           (agent-recall-show-provider-icons nil)
           (agent-recall--metadata (make-hash-table :test 'equal))
           (agent-recall--metadata-loaded-p t))
      (make-directory dir t)
      (with-temp-file file (insert "# Transcript\n\n---\n\n## User\nHello\n"))
      (with-temp-buffer
        (setq major-mode 'agent-shell-mode)
        (setq-local agent-shell--state
                    (agent-shell--make-state :buffer (current-buffer)))
        (setq-local agent-shell--transcript-file file)
        (map-put! (map-elt agent-shell--state :session) :id "ses_abc123")
        (agent-recall-track-sessions)
        (dolist (title '("Initial title" "Updated title"))
          (setf (map-elt (map-elt agent-shell--state :session) :title) title)
          (agent-shell--emit-event :event 'session-title-changed)
          (should (equal title (plist-get (gethash file agent-recall--index) :title)))
          (should (equal "ses_abc123" (agent-recall--read-embedded-session-id file)))
          (should (string-match-p (regexp-quote title)
                                  (caar (agent-recall--list-transcripts)))))))))

(ert-deftest test-session-title-survives-reindex-in-both-layouts ()
  (agent-recall-test--with-index
    (let* ((workspace (expand-file-name "workspace" root))
           (dir (expand-file-name "project/.agent-shell/transcripts" workspace))
           (extra (expand-file-name "org" root))
           (workspace-alias (expand-file-name "linked-workspace" root))
           (extra-alias (expand-file-name "linked-org" root))
           (markdown (expand-file-name "chat.md" dir))
           (org (expand-file-name "chat.org" extra))
           agent-recall-search-paths
           agent-recall-extra-transcript-dirs)
      (make-directory dir t)
      (make-directory extra t)
      (with-temp-file markdown
        (insert "# Transcript\n**Title:** Markdown title\n\n---\n\n## User\nHi\n"))
      (with-temp-file org
        (insert "#+TITLE: Transcript\n#+PROPERTY: Session_Title Org title\n\n** User\nHi\n"))
      (make-symbolic-link workspace workspace-alias)
      (make-symbolic-link extra extra-alias)
      (dolist (aliases '(nil t))
        (setq agent-recall-search-paths
              (list (file-name-as-directory (if aliases workspace-alias workspace)))
              agent-recall-extra-transcript-dirs
              (list (list :dir (if aliases extra-alias extra))))
        (agent-recall-reindex)
        (should (equal "Markdown title" (plist-get (gethash markdown agent-recall--index) :title)))
        (should (equal "Org title" (plist-get (gethash org agent-recall--index) :title)))
        (dolist (file (list markdown org))
          (should (equal (directory-file-name (file-name-directory file))
                         (plist-get (gethash file agent-recall--index) :dir)))
          (agent-recall--index-add file))
        (should (= 2 (hash-table-count agent-recall--index)))))))

(ert-deftest test-opencode-id-all-header-variants ()
  (dolist (fixture '((".md" . "**Session:**") (".md" . "**Session ID:**")
                     (".org" . "#+PROPERTY: Session") (".org" . "#+PROPERTY: Session_ID")))
    (agent-recall-test--with-index
      (let ((file (expand-file-name (concat "chat" (car fixture)) root)))
        (with-temp-file file (insert (cdr fixture) " ses_AbC123 \n"))
        (should (equal "ses_AbC123" (agent-recall--read-embedded-session-id file)))))))

(provide 'test-pr-regressions)
;;; test-pr-regressions.el ends here

(defvar elpaca-installer-version 0.11)
(defvar elpaca-directory (expand-file-name "elpaca/" user-emacs-directory))
(defvar elpaca-builds-directory (expand-file-name "builds/" elpaca-directory))
(defvar elpaca-repos-directory (expand-file-name "repos/" elpaca-directory))
(defvar elpaca-order '(elpaca :repo "https://github.com/progfolio/elpaca.git"
                              :ref nil :depth 1 :inherit ignore
                              :files (:defaults "elpaca-test.el" (:exclude "extensions"))
                              :build (:not elpaca--activate-package)))
(let* ((repo  (expand-file-name "elpaca/" elpaca-repos-directory))
       (build (expand-file-name "elpaca/" elpaca-builds-directory))
       (order (cdr elpaca-order))
       (default-directory repo))
  (add-to-list 'load-path (if (file-exists-p build) build repo))
  (unless (file-exists-p repo)
    (make-directory repo t)
    (when (<= emacs-major-version 28) (require 'subr-x))
    (condition-case-unless-debug err
        (if-let* ((buffer (pop-to-buffer-same-window "*elpaca-bootstrap*"))
                  ((zerop (apply #'call-process `("git" nil ,buffer t "clone"
                                                  ,@(when-let* ((depth (plist-get order :depth)))
                                                      (list (format "--depth=%d" depth) "--no-single-branch"))
                                                  ,(plist-get order :repo) ,repo))))
                  ((zerop (call-process "git" nil buffer t "checkout"
                                        (or (plist-get order :ref) "--"))))
                  (emacs (concat invocation-directory invocation-name))
                  ((zerop (call-process emacs nil buffer nil "-Q" "-L" "." "--batch"
                                        "--eval" "(byte-recompile-directory \".\" 0 'force)")))
                  ((require 'elpaca))
                  ((elpaca-generate-autoloads "elpaca" repo)))
            (progn (message "%s" (buffer-string)) (kill-buffer buffer))
          (error "%s" (with-current-buffer buffer (buffer-string))))
      ((error) (warn "%s" err) (delete-directory repo 'recursive))))
  (unless (require 'elpaca-autoloads nil t)
    (require 'elpaca)
    (elpaca-generate-autoloads "elpaca" repo)
    (let ((load-source-file-function nil)) (load "./elpaca-autoloads"))))
(add-hook 'after-init-hook #'elpaca-process-queues)
(elpaca `(,@elpaca-order))

;; Install use-package support
(elpaca elpaca-use-package
  ;; Enable use-package :ensure support for Elpaca.
  (elpaca-use-package-mode)
  (setq use-package-always-ensure t))

(use-package transient
  :defer t)

(use-package emacs
  :ensure nil
  :config

  (mapc
   (lambda (string)
     (add-to-list 'load-path (locate-user-emacs-file string)))
   '("mattern"))

  ;; https://protesilaos.com/codelog/2024-11-28-basic-emacs-configuration/#h:5a631dfa-a8db-43f4-bd7a-92ce49c54226
  (defun dom--keyboard-quit-dwim ()
    "Do-What-I-Mean behaviour for a general `keyboard-quit'."
    (interactive)
    (cond
     ((region-active-p)
      (keyboard-quit))
     ((derived-mode-p 'completion-list-mode)
      (delete-completion-window))
     ((> (minibuffer-depth) 0)
      (abort-recursive-edit))
     (t
      (keyboard-quit))))

    (defun dom--indent-buffer ()
    "Function to indent the entire buffer automatically"
    (interactive)
    (save-excursion
      (indent-region (point-min) (point-max) nil))
    (save-buffer))

  (define-key global-map (kbd "C-g") #'dom--keyboard-quit-dwim)

  :init
  (save-place-mode 1)
  (menu-bar-mode -1)
  (tool-bar-mode -1)
  (scroll-bar-mode -1)
  (electric-pair-mode 1)
  (savehist-mode 1)
  (blink-cursor-mode -1)
	(recentf-mode 1)
	(delete-selection-mode 1)
	(cua-selection-mode 1)
	(load-theme 'modus-vivendi-tinted)
  :custom
  (native-comp-async-report-warnings-errors nil)
  (show-trailing-whitespace t)
  (project-switch-commands 'project-find-file)
  (backup-directory-alist
   '(("." . "~/.local/state/emacs/backups")))
  (create-lockfiles nil)
  (visible-bell t)
  (tab-width 2)
  :custom-face
  (default ((t (:family "CommitMono Nerd Font" :height 120))))
  (variable-pitch ((t (:family "Inter Variable" :height 120))))
  :hook
  (before-save . delete-trailing-whitespace)
	(prog-mode . hl-line-mode)
  :bind
	("M-h" . windmove-left)
  ("M-j" . windmove-down)
  ("M-k" . windmove-up)
  ("M-l" . windmove-right)
	("M-L" . tab-line-switch-to-next-tab)
	("M-H" . tab-line-switch-to-prev-tab)
  ("C-c b e" . eval-buffer)
  ("C-c b i" . domacs/indent-buffer)
  ("C-c q r" . restart-emacs)
	("C-c s r" . recentf-open)
	("C-c I" . string-insert-rectangle)
  ("<escape>" . keyboard-escape-quit)
  )

(use-package window
  :ensure nil
  :config
  (defun split-window-sensibly-prefer-horizontal (&optional window)
    "Based on split-window-sensibly, but designed to prefer a horizontal split,
  i.e. windows tiled side-by-side."
    (let ((window (or window (selected-window))))
      (or (and (window-splittable-p window t)
	             ;; Split window horizontally
	             (with-selected-window window
		             (split-window-right)))
	        (and (window-splittable-p window)
	             ;; Split window vertically
	             (with-selected-window window
		             (split-window-below)))
	        (and
	         (let ((frame (window-frame window)))
	           (or
	            (eq window (frame-root-window frame))
	            (catch 'done
		            (walk-window-tree (lambda (w)
				                            (unless (or (eq w window)
						                                    (window-dedicated-p w))
				                              (throw 'done nil)))
				                          frame)
		            t)))
	         (not (window-minibuffer-p window))
	         (let ((split-width-threshold 0))
	           (when (window-splittable-p window t)
	             (with-selected-window window
		             (split-window-right))))))))

  (defun split-window-really-sensibly (&optional window)
    (let ((window (or window (selected-window))))
      (if (> (window-total-width window) (* 2 (window-total-height window)))
	        (with-selected-window window (split-window-sensibly-prefer-horizontal window))
	      (with-selected-window window (split-window-sensibly window)))))
  :custom
  (split-height-threshold 4)
  (split-width-threshold 40)
  (split-window-preferred-function 'split-window-really-sensibly)
  )


(use-package which-key
  :defer t
  :custom
  (which-key-prefix-prefix " ")
  (which-key-separator " > ")
  (which-key-max-display-columns 1)
  (which-key-add-column-padding 5)
  (which-key-frame-max-width 200)
  (which-key-max-description-length 60)
  (which-key-side-window-max-width 0.6)
  :config
  (which-key-mode 1)
  (which-key-add-key-based-replacements "C-c b" "Buffer")
  (which-key-add-key-based-replacements "C-c n" "Notes")
  (which-key-add-key-based-replacements "C-c q" "Power")
  (which-key-add-key-based-replacements "C-c u" "UI")
  )

(use-package which-key-posframe
  :custom
  (which-key-posframe-poshandler 'posframe-poshandler-window-bottom-right-corner)
  :config
  (which-key-posframe-mode))

(use-package doom-modeline
	:custom
	(doom-modeline-buffer-file-name-style 'auto)
	:init
	(doom-modeline-mode 1))

(use-package all-the-icons)

(use-package centaur-tabs
	:config
	(centaur-tabs-group-by-projectile-project)
	(centaur-tabs-change-fonts "Inter Variable" 120)
	:init
		(centaur-tabs-mode t)
  :custom
	(centaur-tabs-style "bar")
	(centaur-tabs-set-icons t)
	(centaur-tabs-icon-type 'all-the-icons)
	(centaur-tabs-set-modified-marker t)
(centaur-tabs-height 40)
  :bind
  ("M-H" . centaur-tabs-backward)
  ("M-L" . centaur-tabs-forward))

(use-package vertico
  :defer t
  :custom
  (vertico-scroll-margin 0) ;; Different scroll margin
  (vertico-count 15) ;; Show more candidates
  (vertico-resize t) ;; Grow and shrink the Vertico minibuffer
  (vertico-cycle t) ;; Enable cycling for `vertico-next/previous'
  :init
  (vertico-mode))

(use-package orderless
  :defer t
  :custom
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :defer t
  :bind (:map minibuffer-local-map
	            ("M-A" . marginalia-cycle))
  :init
  (marginalia-mode))

(use-package consult
  :defer t
  :bind
  ("C-c ," . consult-line)
  ("C-c <SPC>" . consult-buffer)
  )

(use-package corfu
  :custom
  (corfu-cycle t)
  (corfu-auto t)
  (corfu-quit-no-match 'separator)
  :init
  (global-corfu-mode)
  :bind
  (:map corfu-map
  	    ("RET" . nil)
  	    )
  )

(use-package cape
  :bind ("C-c p" . cape-prefix-map)
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-elisp-block)
  )

(use-package yasnippet-capf
  :after cape yasnippet
  :config
  (add-to-list 'completion-at-point-functions #'yasnippet-capf))

(use-package yasnippet
  :custom
  (yas-snippet-dirs
   '("~/.config/emacs/snippets"))
  :init
  (yas-global-mode 1)
  :bind
  ("C-c s i" . yas-insert-snippet))

(use-package magit
  :defer t
  :custom
  (magit-log-margin '(t age magit-log-margin-width t 20))
  (magit-section-initial-visibility-alist
   '((stashes . hide)
     (magit-insert-untracked-files . show)
     (magit-commit-section . show)
     (magit-unpushed-section . show)))
  :bind
  ("C-c g g" . magit-status)
  )

(use-package org
  :ensure nil
  :defer t
  :config
  (setq org-capture-templates
	      '(("t" "Todo" entry (file+headline "~/Dokumente/notes/tasks.org" "Tasks")
	         "* TODO %?\n  %i")
	        ("n" "Quicknote" entry (file+headline "~/Dokumente/notes/notes.org" "Notes")
	         "* %?\n  %i\n  %a"))
	      )
  (org-indent-mode 1)
  :bind
  ("C-c n t" . org-capture)
  :custom
  (org-startup-folded 'showeverything)
  (calendar-date-style 'european)
  (calendar-week-start-day 1)
  (calendar-month-width 29)
  (calendar-month-digit-width 19)
  (org-agenda-files "~/Dokumente/agendafiles")
  (org-fontify-todo-headline t)
  (org-babel-load-languages (quote ((emacs-lisp . t)
                                    (sql . t))))
  (org-tag-alist
   '(
     ;; Places
     ("project" . ?p)
     ("emacs" . ?e)

     ;; Activities
     ("planning" . ?n)
     ("ansible" . ?a)
     ("update" . ?u)
     ("documentation" . ?d)
     ("email" . ?m)
     ("calls" . ?c)
     ("errands" . ?r)))
  (org-agenda-time-grid
   '((daily today remove-match) (700 800 900 1000 1100 1200 1300 1400 1500 1600 1700)
     " ┄┄┄┄┄ " "┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄"))
	:hook
	(org-mode . org-display-inline-images)
  )

(use-package org-modern
  :defer t
  :custom-face
  (org-headline-todo ((t (:height 120))))
  (org-headline-done ((t (:height 120))))
  (org-modern-todo ((t (:height 120))))
  :custom
  (org-modern-star 'replace)
  (org-modern-todo t)
  (org-modern-replace-stars " ")
  (org-modern-hide-stars " ")
  (org-modern-list '((?+ . "")
		                 (?- . "")
		                 (?* . "")))
  :hook
  (org-mode . org-modern-mode)
  (org-agenda-finalize . org-modern-agenda))

(use-package org-roam
  :defer t
  :custom
  (org-roam-db-autosync-mode t)
  (org-roam-directory "~/Dokumente/notes/01_Roam"))

(use-package org-ql)

(use-package org-journal
  :defer t
  :custom
  (org-journal-file-type 'weekly)
  (org-journal-dir "~/Dokumente/notes/Journal")
  (org-journal-time-format "")
  (org-journal-file-format "%Y%m%d.org")
  )

(use-package consult-org-roam
  :defer t
  :after org-roam
  :init
  ;; Activate the minor mode
  (consult-org-roam-mode 1)
  :custom
  ;; Use `ripgrep' for searching with `consult-org-roam-search'
  (consult-org-roam-grep-func #'consult-ripgrep)
  ;; Configure a custom narrow key for `consult-buffer'
  (consult-org-roam-buffer-narrow-key ?r)
  ;; Display org-roam buffers right after non-org-roam buffers
  ;; in consult-buffer (and not down at the bottom)
  (consult-org-roam-buffer-after-buffers t)
  :config
  ;; Eventually suppress previewing for certain functions
  (consult-customize
   consult-org-roam-forward-links
   :preview-key "M-.")
  :bind
  ("C-c r s" . consult-org-roam-search)
  ("C-c r f" . consult-org-roam-file-find))

;;; Dashboard
(use-package dashboard
  :custom
  (dashboard-center-content t)
  (dashboard-vertically-center-content t)
  (dashboard-startupify-list
   '(
     dashboard-insert-banner
     dashboard-insert-newline
     dashboard-insert-init-info
     dashboard-insert-newline
     dashboard-insert-items
     ))
  (dashboard-set-file-icons t)
  (dashboard-set-heading-icons t)
  (dashboard-startup-banner "~/.config/emacs/images/emacs-logo-1.png")
  (dashboard-items '((recents   . 10)
                     (projects  . 5)
                     (agenda    . 5)))
  :custom-face
  (dashboard-heading ((t (:family "Noto Sans" :weight bold :height 150 :foreground "#7E5CB6"))))
  :config
  (add-hook 'elpaca-after-init-hook #'dashboard-insert-startupify-lists)
  (add-hook 'elpaca-after-init-hook #'dashboard-initialize)
  (dashboard-setup-startup-hook)
	)

(use-package expand-region
  :bind
  ("C-ö" . er/expand-region))

(use-package yaml-mode
  :mode
  ("\\.yml\\'" . yaml-ts-mode)
  ("\\.[0-9][0-9][0-9]\\'" . yaml-ts-mode)
  ("\\.[0-9][0-9]\\'" . yaml-ts-mode)
  ("\\.[0-9]\\'" . yaml-ts-mode)
  )

(use-package ini-mode
  :defer t
  :mode
  ("\\inventory\\'" . ini-mode)
  )

(use-package ansible
  :custom
  (ansible-vault-password-file "/home/dosa/.ansible-secret")
  )

(use-package lua-mode
  :defer t
  )

(use-package password-mode
  :defer t
  :custom
  (password-mode-password-prefix-regexs
   '("Password:\s+"
     ".*_pw:\s+"
     "passwd:\s+"
     "password_.*:\s+"
     "gpg_pass:\s+"
     "secret:\s+"
     "acssharepoint_pw\s+"
     "Passwort:\s+"))
  )

(use-package password-generator
  :defer t
  :custom (password-generator-simple-length 32))

(use-package keychain-environment
  :init
  (keychain-refresh-environment)
  )

(use-package undo-tree
  :custom
  (undo-tree-history-directory-alist
   '(("." . "/tmp/")))
  :init
  (global-undo-tree-mode))


(use-package treemacs
  :defer t
  :config
  (unbind-key "M-L" treemacs-mode-map)
  (unbind-key "M-H" treemacs-mode-map)
  :custom
	(treemacs-user-mode-line-format 'none)
  (treemacs-indentation '(20 px))
  (treemacs--icon-size 24)
  :custom-face
  (treemacs-file-face               ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-nerd-icons-file-face    ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-root-face               ((t (:family "Inter Variable" :height 140 :weight normal))))
  (treemacs-nerd-icons-root-face    ((t (:family "Inter Variable" :height 140 :weight normal))))
  (treemacs-tags-face               ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-hl-line-face            ((t (:family "Inter Variable"))))
  (treemacs-git-added-face          ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-ignored-face        ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-renamed-face        ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-conflict-face       ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-modified-face       ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-untracked-face      ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-unmodified-face     ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-git-commit-diff-face    ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-help-title-face         ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-directory-face          ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-directory-collapsed-face((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-term-node-face          ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-help-column-face        ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-marked-file-face        ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-async-loading-face      ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-header-button-face      ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-fringe-indicator-face   ((t (:family "Inter Variable" :height 120 :weight normal))))
  (treemacs-window-background-face  ((t (:family "Inter Variable" :height 120 :weight normal))))
  :bind
  ("C-c e e" . treemacs)
  )

(use-package treemacs-magit
  :defer t
  )

(use-package vterm
  :defer t
  :custom
  (vterm-max-scrollback 99999)
  (vterm-shell "/usr/bin/zsh")
  :bind
  ("C-c t t" . vterm-other-window)
  (:map vterm-mode-map
				("C-y" . vterm-yank)
  	    ("M-h" . windmove-left)
  	    ("M-j" . windmove-down)
  	    ("M-k" . windmove-up)
  	    ("M-l" . windmove-right)))

(use-package aggressive-indent
  :init
  (aggressive-indent-mode 1)
  )

(require 'mattern)

(setq mattern-config
      '(:position eol
		              :hl-face 'font-lock-comment-face
		              :markers (((
			                        "FIXME"
			                        )
			                       "Attention: Review!"
			                       modus-themes-mark-sel
			                       nil
			                       )
			                      ((
			                        "version_string"
			                        "evd_stereo"
			                        "start_acs"
			                        "copy_script_config"
			                        "asgard_logging_path"
			                        "evd_logging_path"
			                        )
			                       "This Variable is potentially unused"
			                       modus-themes-mark-alt
			                       nil
			                       )
			                      ((
			                        "asgard_backup_path"
			                        "evd_backup_path"
			                        )
			                       "Rollout New Backup (Debian >= 11!"
			                       modus-themes-mark-del
			                       nil
			                       )
			                      (("mattern") "A default for Testing" font-lock-keyword-face nil)
			                      (("base_pw") "base_pw is deprecated, use root_pw!" modus-themes-mark-del nil))))

(defun enable-mattern ()
  "Enable Mattern annotations in the current buffer."
  (interactive)
  (mattern-apply))

(add-hook 'yaml-ts-mode-hook #'enable-mattern)
(add-hook 'before-save-hook #'mattern-update)
(global-set-key (kbd "C-c m u") #'mattern-update)
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-selected-packages '(ef-themes gruvbox-theme)))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )

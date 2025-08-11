;;; mattern.el --- Highlight custom patterns and annotate them -*- lexical-binding: t -*-

;;; Commentary:
;; A simple Emacs plugin to highlight custom patterns in buffers and
;; display annotations using overlays.

;;; Code:

(defun mattern-clear-overlays ()
  "Clear all Mattern overlays in the current buffer."
  (remove-overlays (point-min) (point-max) 'mattern-overlay t))

(defvar mattern-config
  '(:position eol
    :hl-face 'highlight
    :markers ((("mattern") "A default for Testing" font-lock-warning-face "lua")))
  "Configuration for Mattern.")

(defun mattern-apply ()
  "Apply Mattern annotations based on the current configuration."
  (interactive)
  (message "Mattern: Clearing Overlays")
  (mattern-clear-overlays)
  (let* ((markers (plist-get mattern-config :markers))
         (position (plist-get mattern-config :position)))
    (save-excursion
      (goto-char (point-min))
      (while (not (eobp))
        (let ((line (thing-at-point 'line t)))
          (dolist (marker markers)
            (let* ((patterns (nth 0 marker))
                   (text (nth 1 marker))
                   (face (nth 2 marker))
                   (filetype (nth 3 marker)))
                (dolist (pattern patterns)
                  (when (string-match-p pattern line)
                    ;; Ensure overlay is properly created at the end of the line
                    (let ((overlay (make-overlay (line-end-position) (line-end-position))))
                      (overlay-put overlay 'mattern-overlay t)
                      (overlay-put overlay 'after-string
                                   (propertize (concat " " text) 'face face)))))))
        ;; Move to the next line
        (forward-line 1))))))

(defun mattern-update ()
  "Clear and reapply Mattern overlays in the current buffer."
  (interactive)
  (mattern-clear-overlays)
  (mattern-apply))

(provide 'mattern)

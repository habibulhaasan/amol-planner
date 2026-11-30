"use client";
import { useLayoutEffect, useRef, type HTMLAttributes } from "react";

interface Props extends Omit<HTMLAttributes<HTMLSpanElement>, "onChange"> {
  value: string;
  onChange: (v: string) => void;
  onEnter?: () => void;
  onEmptyBlur?: () => void;
}

/**
 * Plain-text contentEditable span. The DOM text is only written when it differs from `value`,
 * so typing never resets the caret.
 */
export default function Editable({ value, onChange, onEnter, onEmptyBlur, ...rest }: Props) {
  const ref = useRef<HTMLSpanElement>(null);
  useLayoutEffect(() => {
    const el = ref.current;
    if (el && el.textContent !== value) el.textContent = value;
  }, [value]);
  return (
    <span
      ref={ref}
      contentEditable
      suppressContentEditableWarning
      spellCheck={false}
      onInput={(e) => onChange(e.currentTarget.textContent || "")}
      onKeyDown={(e) => {
        if (e.key !== "Enter") return;
        e.preventDefault();
        if (!(e.currentTarget.textContent || "").trim()) { e.currentTarget.blur(); return; }
        onEnter?.();
      }}
      onBlur={(e) => { if (!(e.currentTarget.textContent || "").trim()) onEmptyBlur?.(); }}
      onPaste={(e) => {
        e.preventDefault();
        document.execCommand("insertText", false, e.clipboardData.getData("text").replace(/\s+/g, " "));
      }}
      {...rest}
    />
  );
}

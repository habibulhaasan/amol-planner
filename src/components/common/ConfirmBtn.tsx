"use client";
import { useEffect, useRef, useState, type ButtonHTMLAttributes, type ReactNode } from "react";

interface Props extends Omit<ButtonHTMLAttributes<HTMLButtonElement>, "onClick"> {
  onConfirm: () => void;
  armedLabel?: ReactNode;
  enabled?: boolean;
  persistArm?: boolean; // keep armed until clicked (used in popups)
  children: ReactNode;
}

/** Two-step button: first click shows a confirmation label, second click runs the action. */
export default function ConfirmBtn({ onConfirm, armedLabel = "নিশ্চিত?", enabled = true, persistArm = false, children, ...rest }: Props) {
  const [armed, setArmed] = useState(false);
  const t = useRef<number | undefined>(undefined);
  useEffect(() => () => window.clearTimeout(t.current), []);
  return (
    <button
      type="button"
      {...rest}
      onClick={() => {
        if (!enabled) return;
        if (!armed) {
          setArmed(true);
          if (!persistArm) t.current = window.setTimeout(() => setArmed(false), 2500);
          return;
        }
        setArmed(false);
        onConfirm();
      }}
    >
      {armed ? armedLabel : children}
    </button>
  );
}

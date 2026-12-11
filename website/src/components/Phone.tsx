import type { CSSProperties, ReactNode } from "react";

export default function Phone({ children, style, className = "" }: { children: ReactNode; style?: CSSProperties; className?: string }) {
  return (
    <div className={`phone ${className}`} style={style}>
      <div className="phone-screen">
        {children}
      </div>
    </div>
  );
}

import type { ReactNode } from 'react';
import type { Tone } from '../lib/types';

interface NeoBoxProps {
  badge?: string;
  badgeRight?: ReactNode;
  tone?: Tone;
  sm?: boolean;
  onClick?: () => void;
  tight?: boolean;
  children?: ReactNode;
  className?: string;
}

export function NeoBox({
  badge,
  badgeRight,
  tone = 'teal',
  sm = false,
  onClick,
  tight = false,
  children,
  className = '',
}: NeoBoxProps) {
  const classes = [
    'neo-box',
    sm ? 'sm' : '',
    onClick ? 'clickable' : '',
    className,
  ]
    .filter(Boolean)
    .join(' ');

  return (
    <div
      className={classes}
      onClick={onClick}
      role={onClick ? 'button' : undefined}
      tabIndex={onClick ? 0 : undefined}
      onKeyDown={
        onClick
          ? (e) => {
              if (e.key === 'Enter' || e.key === ' ') {
                e.preventDefault();
                onClick();
              }
            }
          : undefined
      }
    >
      {badge && (
        <div className="neo-badge-row">
          <span className={`neo-badge tone-${tone}`}>{badge}</span>
          {badgeRight}
        </div>
      )}
      {children !== undefined && (
        <div className={`neo-body${tight ? ' tight' : ''}`}>{children}</div>
      )}
    </div>
  );
}

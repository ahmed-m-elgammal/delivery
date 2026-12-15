'use client';

// The shape of what is coming, instead of the word "loading" in the middle of
// an empty page: a screen keeps its layout while the data lands.
import layout from './layout.module.css';

export function Skeleton({ lines = 3, title = true }: { lines?: number; title?: boolean }) {
  return (
    <div className={layout.stack} aria-hidden="true">
      {title ? <span className={`${layout.skeleton} ${layout.skeletonTitle}`} /> : null}
      {Array.from({ length: lines }, (_, index) => (
        <span key={index} className={`${layout.skeleton} ${layout.skeletonLine}`} />
      ))}
    </div>
  );
}

export function SkeletonBlock() {
  return <span className={`${layout.skeleton} ${layout.skeletonBlock}`} aria-hidden="true" />;
}

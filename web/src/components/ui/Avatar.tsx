import { avatarHueIndex, initialsOf } from './person-initials';
import styles from './ui.module.css';

const HUE_CLASSES = [
  styles.avatarHue1,
  styles.avatarHue2,
  styles.avatarHue3,
  styles.avatarHue4,
];

interface AvatarProps {
  /** The accessible name of the person. */
  label: string;
  /** The person's name: the avatar shows its initials. */
  name?: string;
  /** One letter to draw instead of the initials, for the signed-in user. */
  initial?: string;
  /** What keeps the colour stable for this person: name plus phone. */
  seed?: string;
  /** A smaller avatar for a card, a bigger one for a bar. */
  size?: 'sm' | 'md';
}

/**
 * A person, drawn as their initials on a colour that stays with them. The
 * colour comes from the person, not from the row, so the same customer is the
 * same colour on every screen and rows stop blurring into each other.
 */
export function Avatar({ label, name, initial, seed, size = 'md' }: AvatarProps) {
  const text = initial ?? (name ? initialsOf(name) : '');
  const hue = HUE_CLASSES[avatarHueIndex(seed, name ?? label) % HUE_CLASSES.length];
  return (
    <span
      className={`${styles.avatar} ${hue} ${size === 'sm' ? styles.avatarSm : ''}`}
      title={label}
      aria-label={label}
      role="img"
    >
      {text}
    </span>
  );
}

/** Run more than one Claude desktop account side by side on macOS. Unofficial. */

export type Theme = 'light' | 'dark' | 'system';

export interface Profile {
  /** `default` is the normal Claude app. */
  name: string;
  open: boolean;
  pid: number | null;
  /** Claude's internal account ID, or null if never signed in. */
  account: string | null;
  theme: Theme;
  /** Path of the profile's app. */
  app: string;
  /** Path of the profile's own data folder (login, settings). */
  dataDir: string;
}

export interface Check {
  id: 'claude-installed' | 'claude-signature' | 'stray-copies' | 'link-handler' | 'shared-account' | string;
  ok: boolean;
  fixed: boolean;
  message: string;
  /** stray-copies: the copies found. */
  paths?: string[];
  /** link-handler: the app claude:// links go to. */
  handler?: string | null;
  /** shared-account: the two profiles on the same account. */
  profiles?: [string, string];
  /** claude-installed: where Claude was looked for. */
  path?: string;
}

export interface DoctorReport {
  ok: boolean;
  problems: number;
  checks: Check[];
}

export interface LoginResult {
  profile: string;
  signedIn: boolean;
  account: string | null;
  previousAccount: string | null;
  /** Other profiles signed in to the same account (usually a mistake). */
  sharedWith: string[];
  reopened: string[];
}

export interface RemoveResult {
  removed: string;
  app: string;
  dataDir: string;
  dataRemoved: boolean;
}

export declare class ClaudeProfilesError extends Error {
  /** 1 for errors, 2 for bad arguments. */
  exitCode: number;
  /** The tool's full message output. */
  stderr: string;
  constructor(message: string, exitCode: number, stderr?: string);
}

export declare const VERSION: string;

/** Path of the bundled `claude-profiles` script (override with CLAUDE_PROFILES_BIN). */
export declare function scriptPath(): string;
export declare function version(): Promise<string>;
export declare function listProfiles(): Promise<Profile[]>;
export declare function sharedAccounts(): Promise<Array<[string, string]>>;
export declare function getProfile(name: string): Promise<Profile | null>;
export declare function create(name: string, options?: { theme?: Theme; force?: boolean }): Promise<Profile>;
export declare function setTheme(name: string, theme: Theme): Promise<Profile>;
export declare function openProfile(name: string): Promise<void>;
export declare function login(
  name: string,
  options?: { quitOthers?: boolean; timeout?: number; echo?: boolean },
): Promise<LoginResult>;
export declare function remove(name: string, options?: { data?: boolean }): Promise<RemoveResult>;
export declare function doctor(options?: { fix?: boolean }): Promise<DoctorReport>;

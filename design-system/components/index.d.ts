// Documentation of the JobworkUI bundle (window.JobworkUI). Not type-checked.
export interface ButtonProps { variant?: 'primary' | 'ghost' | 'danger' | 'success'; disabled?: boolean; type?: 'button' | 'submit'; title?: string; onClick?: () => void; children?: any }
export interface BadgeProps { tone?: 'neutral' | 'red' | 'amber' | 'green' | 'blue' | 'yellow' | 'info'; children?: any }
export interface StatCardProps { label: string; value: any; sub?: string; tone?: 'red' | 'amber' | 'green' | 'yellow'; late?: boolean; selected?: boolean; onClick?: () => void }
export interface TabsProps { tabs: { id: string; label: string }[]; active: string; onChange?: (id: string) => void }
export interface NoteProps { error?: boolean; children?: any }
export interface DataTableColumn { key: string; label: string; num?: boolean; render?: (value: any, row: any) => any }
export interface DataTableProps { columns: DataTableColumn[]; rows: any[]; dense?: boolean; selectedIndex?: number; onRowClick?: (row: any, index: number) => void }
export interface CheckListProps { items: { level: 'red' | 'amber' | 'info' | 'ok'; title: string; detail?: string }[] }
export interface DrawerProps { title: string; onClose?: () => void; children?: any }
export interface FlowBarProps { segments: { label: string; value: number; color: 'seg-wait' | 'seg-open' | 'seg-work' | 'seg-slow' | 'seg-out' | 'seg-end' }[] }
export interface ApprovalStampProps { children?: any }

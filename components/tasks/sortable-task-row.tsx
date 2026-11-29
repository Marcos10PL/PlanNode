"use client";

import { DragHandle } from "@/components/ui/drag-handle";
import { SortableTaskItemProps } from "@/types/props";
import { cn } from "@/utils";
import { useSortable } from "@dnd-kit/react/sortable";
import { TaskRow } from "./task-row";

type Props = SortableTaskItemProps;

export function SortableTaskRow({
  task,
  index,
  members,
  canEdit,
  canManage,
  dragEnabled,
  onUpdateTask,
  subtasks,
  onSubtaskDragEnd,
  onAddSubtask,
  hiddenStatuses,
  defaultSubtasksExpanded,
  onSubtasksExpandedChange,
}: Props) {
  const { ref, handleRef, isDragging } = useSortable({
    id: task.id,
    index,
    group: task.parentTaskId ?? task.status,
    disabled: !dragEnabled,
  });

  return (
    <div ref={ref} className={cn(isDragging && "opacity-50")}>
      <TaskRow
        task={task}
        members={members}
        canEdit={canEdit}
        canManage={canManage}
        onUpdateTask={onUpdateTask}
        subtasks={subtasks}
        onSubtaskDragEnd={onSubtaskDragEnd}
        onAddSubtask={onAddSubtask}
        hiddenStatuses={hiddenStatuses}
        defaultSubtasksExpanded={defaultSubtasksExpanded}
        onSubtasksExpandedChange={onSubtasksExpandedChange}
        dragHandle={
          dragEnabled ? (
            <DragHandle ref={handleRef} className="py-2 px-1 -ml-7.5" />
          ) : undefined
        }
      />
    </div>
  );
}

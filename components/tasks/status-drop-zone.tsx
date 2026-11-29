"use client";

import { TaskStatus } from "@/types/entities";
import { useDroppable } from "@dnd-kit/react";

type Props = {
  status: TaskStatus;
  disabled: boolean;
  className?: string;
  children: React.ReactNode;
};

export function StatusDropZone({
  status,
  disabled,
  className,
  children,
}: Props) {
  const { ref } = useDroppable({
    id: status,
    collisionPriority: 1,
    disabled,
  });

  return (
    <div ref={ref} className={className}>
      {children}
    </div>
  );
}

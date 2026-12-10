import { createWriteStream } from "node:fs";
import { mkdir } from "node:fs/promises";
import { join } from "node:path";
import { pathToFileURL } from "node:url";
import { attendanceInsight } from "../src/modules/students/attendanceInsights.js";
import { writePdf, writeXlsx } from "../src/modules/teachers/teacher.report-files.js";

export function sampleReport(size = 29) {
  const startsAt = new Date("2026-12-03T09:00:00Z");
  return {
    title: "Monthly attendance", institution: "Example Institute", teacher: "Demo Teacher",
    className: "Year 3 · Section A", subjectName: "Computer Science", period: "2026–2027",
    from: "2026-12-01", to: "2026-12-10", generatedAt: new Date("2026-12-11T08:00:00Z"),
    policyText: "Target 80%. Present, late and excused count as attended. Eligible unmarked sessions count as absent.",
    rows: Array.from({ length: size }, (_, i) => {
      const present = i % 3 === 0 ? 0 : 1;
      return {
        name: i === 0 ? "Demo Student With a Particularly Long Name for Layout Testing" : "Demo Student " + (i + 1),
        rollNumber: "DEMO-" + (i + 1), targetPercent: 80, total: 1, present, attended: present, missed: 1 - present,
        ...attendanceInsight(present, 1, 80),
        history: [{ startsAt, kind: "LECTURE", status: present ? "PRESENT" : "ABSENT", recordedStatus: present ? "PRESENT" : "UNMARKED" }],
      };
    }),
  };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const directory = process.argv[2];
  if (!directory) throw new Error("Supply an output folder for synthetic examples.");
  await mkdir(directory, { recursive: true });
  await Promise.all([
    writeXlsx(sampleReport(), createWriteStream(join(directory, "blumark-attendance-example.xlsx"))),
    writePdf(sampleReport(), createWriteStream(join(directory, "blumark-attendance-example.pdf"))),
  ]);
}

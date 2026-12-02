import { beforeEach, describe, expect, it, vi } from "vitest";

const repository = vi.hoisted(() => ({
  findTeacherProfile: vi.fn(),
  findTeacherStudyMaterialForManagement: vi.fn(),
  updateTeacherStudyMaterial: vi.fn(),
}));
const storage = vi.hoisted(() => ({
  uploadStudyMaterial: vi.fn(),
  getStudyMaterialSignedUrl: vi.fn(),
  deleteStudyMaterialObject: vi.fn(),
}));
vi.mock("../src/modules/teachers/teacher.repository.js", () => repository);
vi.mock("../src/utils/s3Storage.js", () => storage);

const { updateTeacherStudyMaterial } = await import("../src/modules/teachers/teacher.service.js");
const teacher = { id: "teacher", institutionId: "institution", role: "TEACHER" };
const replace = () => updateTeacherStudyMaterial(teacher, "material", {}, { mimetype: "application/pdf" });

beforeEach(() => {
  vi.resetAllMocks();
  repository.findTeacherProfile.mockResolvedValue({ id: teacher.id });
  repository.findTeacherStudyMaterialForManagement.mockResolvedValue({
    storageKey: "old",
    classSubjectId: "assignment",
  });
  storage.uploadStudyMaterial.mockResolvedValue({ storageKey: "new" });
  storage.getStudyMaterialSignedUrl.mockResolvedValue("signed-url");
  storage.deleteStudyMaterialObject.mockResolvedValue();
});

describe("study material replacement", () => {
  it("cleans up an unreferenced upload when signing fails", async () => {
    storage.getStudyMaterialSignedUrl.mockRejectedValue(new Error("Signing failed"));
    await expect(replace()).rejects.toThrow("Signing failed");
    expect(repository.updateTeacherStudyMaterial).not.toHaveBeenCalled();
    expect(storage.deleteStudyMaterialObject).toHaveBeenCalledExactlyOnceWith("new");
  });

  it("retains the referenced upload when old-object cleanup fails", async () => {
    repository.updateTeacherStudyMaterial.mockResolvedValue({ storageKey: "new" });
    storage.deleteStudyMaterialObject.mockRejectedValue(new Error("Cleanup unavailable"));
    await expect(replace()).resolves.toMatchObject({
      material: { storageKey: "new", downloadUrl: "signed-url" },
    });
    expect(repository.updateTeacherStudyMaterial).toHaveBeenCalledWith(expect.objectContaining({
      teacherId: teacher.id,
      institutionId: teacher.institutionId,
      expectedStorageKey: "old",
      data: { storageKey: "new", fileType: "application/pdf" },
    }));
    expect(storage.deleteStudyMaterialObject).toHaveBeenCalledExactlyOnceWith("old");
  });

  it("rejects a stale replacement and removes only its upload", async () => {
    repository.updateTeacherStudyMaterial.mockRejectedValue({ code: "P2025" });
    await expect(replace()).rejects.toMatchObject({ statusCode: 409 });
    expect(storage.deleteStudyMaterialObject).toHaveBeenCalledExactlyOnceWith("new");
  });
});

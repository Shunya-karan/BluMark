import { S3Client } from "@aws-sdk/client-s3";

export const AWS_REGION = process.env.AWS_REGION;
export const AWS_S3_BUCKET_NAME = process.env.AWS_S3_BUCKET_NAME;

export const SIGNED_URL_EXPIRY = Number(
  process.env.AWS_S3_SIGNED_URL_EXPIRY || 300
);

if (!Number.isInteger(SIGNED_URL_EXPIRY) || SIGNED_URL_EXPIRY < 1 || SIGNED_URL_EXPIRY > 900) {
  throw new Error("AWS_S3_SIGNED_URL_EXPIRY must be an integer from 1 to 900 seconds");
}

export const s3Client = new S3Client({
  region: AWS_REGION,
});
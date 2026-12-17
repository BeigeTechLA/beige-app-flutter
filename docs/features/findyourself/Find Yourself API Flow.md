# **Find Yourself API Flow — App Developer Guide**

## **Request routing**

Use the app’s existing B2C API base URL, authentication token, and mobile headers for API requests. The app backend proxies these requests to the web API.

Upload the query photo directly to Google Cloud Storage using the URL and fields returned by the upload policy.

The paths below are relative to `/v1`.

## **1\. Load available folders**

Call when the Find Yourself screen opens:

```
GET /external-file-manager/workspaces
```

Example response:

```
{
  "success": true,
  "data": {
    "workspaces": [
      {
        "externalId": "5206",
        "folderName": "corporate_harsh_#5206",
        "rootPath": "corporate_harsh_#5206/",
        "fullPath": "Website_Shoots_Flow/corporate_harsh_#5206/",
        "consoleUrl": "https://console.cloud.google.com/storage/browser/beigestorage1/corporate_harsh_%235206",
        "fileCount": 25,
        "createdAt": "2026-09-02T06:38:01.417Z",
        "updatedAt": "2026-12-14T06:43:14.177Z",
        "projectName": "CORPORATE Shoot - harsh"
      }
    ],
    "pagination": {
      "page": 1,
      "limit": 19,
      "total": 19,
      "totalPages": 1,
      "hasNextPage": false,
      "hasPreviousPage": false
    }
  }
}
```

Display `data.workspaces` as selectable folders and retain each selected folder’s `externalId`. The example shows one workspace; the API may return more.

## **2\. Check each selected folder’s index status**

Call once per selected folder when the user selects folders:

```
GET /external-file-manager/face-scan/index-status/{externalId}
```

Example:

```
GET /external-file-manager/face-scan/index-status/5206
```

Example response:

```
{
  "success": true,
  "message": "Face index status fetched",
  "data": {
    "externalId": "5206",
    "state": "ready",
    "totalCandidates": 25,
    "readyCandidates": 3,
    "skippedCandidates": 22,
    "indexingCandidates": 0,
    "failedCandidates": 0,
    "pendingCandidates": 0,
    "coverage": 1
  }
}
```

Use this response to show whether a folder is ready or still preparing. Scanning can proceed while indexing continues.

## **3\. Request an upload policy once per photo**

After the user chooses or takes a photo, call this endpoint **once for that photo**, even if multiple folders are selected:

```
POST /external-file-manager/face-scan/query-upload-policy
Content-Type: application/json
```

Request:

```
{
  "externalId": "5206",
  "fileContentType": "image/jpeg",
  "fileSize": 278930
}
```

Use an `externalId` from one of the selected folders. The same uploaded photo and `scanImagePath` are used for a separate scan job for each selected folder.

Example response:

```
{
  "success": true,
  "data": {
    "url": "https://storage.googleapis.com/beigestorage1/",
    "fields": {
      "success_action_status": "201",
      "Content-Type": "image/jpeg",
      "key": "Website_Shoots_Flow/_face_scan_queries/2026-12-16/5206-1797397707672-6b221ccbf1b81bfc513c943d.jpg",
      "x-goog-date": "20261216T050827Z",
      "x-goog-credential": "beigeapp@beige-app.iam.gserviceaccount.com/20261216/auto/storage/goog4_request",
      "x-goog-algorithm": "GOOG4-RSA-SHA256",
      "policy": "<signed-policy>",
      "x-goog-signature": "<signature>"
    },
    "filePath": "Website_Shoots_Flow/_face_scan_queries/2026-12-16/5206-1797397707672-6b221ccbf1b81bfc513c943d.jpg",
    "success": true,
    "scanImagePath": "_face_scan_queries/2026-12-16/5206-1797397707672-6b221ccbf1b81bfc513c943d.jpg"
  }
}
```

The policy values are signed and time-limited. Use the returned `url` and `fields` to make a multipart form upload directly to storage. Include every returned field and the photo file. A successful storage upload returns HTTP `201`. Keep `data.scanImagePath` for the scan jobs.

## **4\. Create one scan job per selected folder**

After the storage upload succeeds, create a job for **each** selected folder. Use that folder’s `externalId` and the same uploaded `scanImagePath`.

```
POST /external-file-manager/face-scan/jobs
Content-Type: application/json
```

Request example for folder `5206`:

```
{
  "externalId": "5206",
  "scanImagePath": "_face_scan_queries/2026-12-16/5206-1797397707672-6b221ccbf1b81bfc513c943d.jpg",
  "threshold": 0.78,
  "minScore": 0.78,
  "maxResults": 60,
  "candidateLimit": 50,
  "fallbackCandidateLimit": 70,
  "backgroundReindex": true,
  "backgroundBatchLimit": 120,
  "backgroundConcurrency": 2
}
```

For another selected folder, make another request with its `externalId` and the same `scanImagePath`.

Example response:

```
{
  "success": true,
  "message": "Face scan job queued",
  "data": {
    "jobId": "6b221ccef1b81bfc513c943e",
    "externalId": "5206",
    "status": "queued",
    "queueMode": "mongo"
  }
}
```

Store each returned `jobId` with its `externalId`. The API checks access for each folder when its job is created.

## **5\. Poll each job until it completes**

Poll each job every few seconds while its status is `queued` or `processing`:

```
GET /external-file-manager/face-scan/jobs/{jobId}?externalId={externalId}
```

Example:

```
GET /external-file-manager/face-scan/jobs/6b221ccef1b81bfc513c943e?externalId=5206
```

Example response while processing:

```
{
  "success": true,
  "data": {
    "jobId": "6b221ccef1b81bfc513c943e",
    "externalId": "5206",
    "status": "processing",
    "result": null,
    "errorMessage": null,
    "attempts": 1,
    "queuedAt": "2026-12-16T05:08:30.704Z",
    "startedAt": "2026-12-16T05:08:30.743Z",
    "completedAt": null
  }
}
```

Stop polling when the status is `completed` or `failed`.

## **6\. Combine and display results**

Read matches from `data.result.matches` for each successfully completed job.

Example completed response:

```
{
  "success": true,
  "data": {
    "jobId": "6b221ccef1b81bfc513c943e",
    "externalId": "5206",
    "status": "completed",
    "result": {
      "externalId": "5206",
      "scanMode": "indexed_plus_fallback_scan",
      "integrated": true,
      "candidatesCount": 25,
      "indexedCandidatesCount": 3,
      "scannedCandidatesCount": 3,
      "liveFallbackTriggered": false,
      "backgroundIndexQueued": 22,
      "noFaceDetectedInScanImage": false,
      "minScore": 0.78,
      "indexStatus": {
        "state": "ready",
        "totalCandidates": 25,
        "readyCandidates": 3,
        "skippedCandidates": 22,
        "indexingCandidates": 0,
        "failedCandidates": 0,
        "pendingCandidates": 0,
        "coverage": 1
      },
      "matches": [
        {
          "path": "corporate_harsh_#5206/Post-Production/Raw Footage/sample pic.jpg",
          "name": "sample pic.jpg",
          "score": 0.9999607880979033,
          "confidence": 0.9999607880979033,
          "queryFaceIndex": 0,
          "candidateFaceIndex": 0,
          "queryFacesDetected": 1,
          "candidateFacesDetected": 1
        }
      ],
      "provider": "deepface-indexed+deepface"
    },
    "errorMessage": null,
    "attempts": 1,
    "queuedAt": "2026-12-16T05:08:30.704Z",
    "startedAt": "2026-12-16T05:08:30.743Z",
    "completedAt": "2026-12-16T05:08:36.417Z"
  }
}
```

Combine the `matches` arrays from completed jobs. Show “No matches found” only after every selected-folder job completes successfully with no matches. If a job fails, show that folder’s error rather than treating it as a no-match result.

## **7\. Load matched photos**

A match may include `path` without an image URL. Request a view URL for each matched image that needs to be displayed:

```
POST /external-file-manager/file-view-url
Content-Type: application/json
```

Request:

```
{
  "filepath": "corporate_harsh_#5206/Post-Production/Raw Footage/sample pic.jpg",
  "thumbnail": true
}
```

Set `thumbnail` to `true` for a thumbnail. Use `false` or omit it for the original view URL.

Example response:

```
{
  "success": true,
  "data": {
    "url": "<signed-view-url>",
    "duration": 7
  }
}
```

Use `data.url` to display the matched photo. The signed URL is temporary; request a new one if it expires.

## **Multi-folder request sequence**

```
Load workspaces
  → Check index status for each selected folder
  → Request one upload policy for the chosen photo
  → Upload the photo once to storage
  → Create a scan job for each selected folder using the same scanImagePath
  → Poll each job
  → Combine the matches
  → Request view URLs for matched photos as needed
```


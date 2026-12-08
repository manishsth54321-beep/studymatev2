<?php
declare(strict_types=1);

namespace StudyMate\Http\Controllers;

use StudyMate\Core\Request;
use StudyMate\Core\Response;
use StudyMate\Exceptions\ApiException;
use StudyMate\Repositories\StudySessionRepository;
use StudyMate\Repositories\SubjectRepository;
use StudyMate\Support\Validator;

final class StudySessionController
{
    private StudySessionRepository $sessions;
    private SubjectRepository $subjects;

    public function __construct(?StudySessionRepository $sessions = null, ?SubjectRepository $subjects = null)
    {
        $this->sessions = $sessions ?? new StudySessionRepository();
        $this->subjects = $subjects ?? new SubjectRepository();
    }

    /** @param array<string, int> $params */
    public function index(Request $request, array $params = []): Response
    {
        $userId = $request->userId();
        $filters = [];

        if ($request->hasQuery('subject_id')) {
            $subjectId = Validator::positiveInt($request->query('subject_id'));
            if ($subjectId === null) {
                throw new ApiException('Invalid subject_id filter.', 422);
            }
            $filters['subject_id'] = $subjectId;
        }

        if ($request->hasQuery('from')) {
            $from = Validator::date((string) $request->query('from'));
            if ($from === null) {
                throw new ApiException('Invalid from date filter.', 422);
            }
            $filters['from'] = $from;
        }

        if ($request->hasQuery('to')) {
            $to = Validator::date((string) $request->query('to'));
            if ($to === null) {
                throw new ApiException('Invalid to date filter.', 422);
            }
            $filters['to'] = $to;
        }

        $sessions = $this->sessions->allForUser($userId, $filters);
        $totalMinutes = array_sum(array_column($sessions, 'duration_minutes'));

        return Response::json([
            'success'        => true,
            'summary'        => [
                'session_count' => count($sessions),
                'total_minutes' => $totalMinutes,
                'total_hours'   => round($totalMinutes / 60.0, 2),
            ],
            'subject_totals' => $this->sessions->subjectTotals($userId),
            'data'           => $sessions,
        ]);
    }

    /** @param array<string, int> $params */
    public function show(Request $request, array $params): Response
    {
        $session = $this->sessions->find($params['id'], $request->userId());
        if ($session === null) {
            throw new ApiException('Study session not found.', 404);
        }

        return Response::json(['success' => true, 'data' => $session]);
    }

    /** @param array<string, int> $params */
    public function store(Request $request, array $params = []): Response
    {
        $input = $request->json();
        $userId = $request->userId();

        $subjectId = Validator::positiveInt($input['subject_id'] ?? null);
        $duration = Validator::positiveInt($input['duration_minutes'] ?? null);
        $studyDate = date('Y-m-d');
        $errors = [];

        if ($subjectId === null) {
            $errors['subject_id'] = 'A valid subject_id is required.';
        } elseif (!$this->subjects->ownedBy($subjectId, $userId)) {
            $errors['subject_id'] = 'Subject not found or does not belong to the user.';
        }

        if ($duration === null || $duration > 1440) {
            $errors['duration_minutes'] = 'duration_minutes must be an integer between 1 and 1440.';
        }

        if (array_key_exists('study_date', $input) && $input['study_date'] !== null && trim((string) $input['study_date']) !== '') {
            $parsed = Validator::date((string) $input['study_date']);
            if ($parsed === null) {
                $errors['study_date'] = 'study_date must be a valid YYYY-MM-DD date.';
            } else {
                $studyDate = $parsed;
            }
        }

        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }

        $id = $this->sessions->create($userId, $subjectId, $duration, $studyDate);

        return Response::json([
            'success'        => true,
            'message'        => 'Study session logged.',
            'data'           => $this->sessions->find($id, $userId),
            'subject_totals' => $this->sessions->subjectTotals($userId),
        ], 201);
    }

    /** @param array<string, int> $params */
    public function destroy(Request $request, array $params): Response
    {
        if (!$this->sessions->deleteOwned($params['id'], $request->userId())) {
            throw new ApiException('Study session not found.', 404);
        }

        return Response::json(['success' => true, 'message' => 'Study session deleted.']);
    }
}

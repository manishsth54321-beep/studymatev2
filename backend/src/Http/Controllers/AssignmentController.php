<?php
declare(strict_types=1);

namespace StudyMate\Http\Controllers;

use StudyMate\Core\Request;
use StudyMate\Core\Response;
use StudyMate\Exceptions\ApiException;
use StudyMate\Repositories\AssignmentRepository;
use StudyMate\Repositories\SubjectRepository;
use StudyMate\Support\Validator;

final class AssignmentController
{
    private const STATUSES = ['pending', 'completed'];

    private AssignmentRepository $assignments;
    private SubjectRepository $subjects;

    public function __construct(?AssignmentRepository $assignments = null, ?SubjectRepository $subjects = null)
    {
        $this->assignments = $assignments ?? new AssignmentRepository();
        $this->subjects = $subjects ?? new SubjectRepository();
    }

    /** @param array<string, int> $params */
    public function index(Request $request, array $params = []): Response
    {
        $filters = [];

        if ($request->hasQuery('subject_id')) {
            $subjectId = Validator::positiveInt($request->query('subject_id'));
            if ($subjectId === null) {
                throw new ApiException('Invalid subject_id filter.', 422);
            }
            $filters['subject_id'] = $subjectId;
        }

        if ($request->hasQuery('status')) {
            $status = trim((string) $request->query('status'));
            if (!in_array($status, self::STATUSES, true)) {
                throw new ApiException('Invalid status filter. Allowed: pending, completed.', 422);
            }
            $filters['status'] = $status;
        }

        return Response::json([
            'success' => true,
            'data'    => $this->assignments->allForUser($request->userId(), $filters),
        ]);
    }

    /** @param array<string, int> $params */
    public function show(Request $request, array $params): Response
    {
        $assignment = $this->assignments->find($params['id'], $request->userId());
        if ($assignment === null) {
            throw new ApiException('Assignment not found.', 404);
        }

        return Response::json(['success' => true, 'data' => $assignment]);
    }

    /** @param array<string, int> $params */
    public function store(Request $request, array $params = []): Response
    {
        $input = $request->json();
        $userId = $request->userId();

        $subjectId = Validator::positiveInt($input['subject_id'] ?? null);
        $title = trim((string) ($input['title'] ?? ''));
        $description = Validator::optionalText($input['description'] ?? null);
        $status = Validator::optionalText($input['status'] ?? null) ?? 'pending';
        $estimatedHours = 2;
        $dueDate = null;
        $errors = [];

        if ($subjectId === null) {
            $errors['subject_id'] = 'A valid subject_id is required.';
        } elseif (!$this->subjects->ownedBy($subjectId, $userId)) {
            $errors['subject_id'] = 'Subject not found or does not belong to the user.';
        }

        if ($title === '' || mb_strlen($title) > 150) {
            $errors['title'] = 'Title is required and must be at most 150 characters.';
        }

        if (array_key_exists('estimated_hours', $input) && $input['estimated_hours'] !== null && $input['estimated_hours'] !== '') {
            $hours = Validator::estimatedHours($input['estimated_hours']);
            if ($hours === null) {
                $errors['estimated_hours'] = 'estimated_hours must be an integer between 1 and 500.';
            } else {
                $estimatedHours = $hours;
            }
        }

        if (!in_array($status, self::STATUSES, true)) {
            $errors['status'] = 'Status must be one of: pending, completed.';
        }

        if (array_key_exists('due_date', $input) && $input['due_date'] !== null && trim((string) $input['due_date']) !== '') {
            $dueDate = Validator::dateTime((string) $input['due_date']);
            if ($dueDate === null) {
                $errors['due_date'] = 'due_date must be a valid date or datetime string.';
            }
        }

        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }

        $id = $this->assignments->create($userId, $subjectId, $title, $description, $dueDate, $estimatedHours, $status);

        return Response::json([
            'success' => true,
            'message' => 'Assignment created.',
            'data'    => $this->assignments->find($id, $userId),
        ], 201);
    }

    /** @param array<string, int> $params */
    public function update(Request $request, array $params): Response
    {
        $id = $params['id'];
        $userId = $request->userId();

        if (!$this->assignments->ownedBy($id, $userId)) {
            throw new ApiException('Assignment not found.', 404);
        }

        $input = $request->json();
        $columns = [];
        $errors = [];

        if (array_key_exists('subject_id', $input)) {
            $subjectId = Validator::positiveInt($input['subject_id']);
            if ($subjectId === null || !$this->subjects->ownedBy($subjectId, $userId)) {
                $errors['subject_id'] = 'Subject not found or does not belong to the user.';
            } else {
                $columns['subject_id'] = $subjectId;
            }
        }

        if (array_key_exists('title', $input)) {
            $title = trim((string) $input['title']);
            if ($title === '' || mb_strlen($title) > 150) {
                $errors['title'] = 'Title must be non-empty and at most 150 characters.';
            } else {
                $columns['title'] = $title;
            }
        }

        if (array_key_exists('description', $input)) {
            $columns['description'] = Validator::optionalText($input['description']);
        }

        if (array_key_exists('due_date', $input)) {
            if ($input['due_date'] === null || trim((string) $input['due_date']) === '') {
                $columns['due_date'] = null;
            } else {
                $dueDate = Validator::dateTime((string) $input['due_date']);
                if ($dueDate === null) {
                    $errors['due_date'] = 'due_date must be a valid date or datetime string.';
                } else {
                    $columns['due_date'] = $dueDate;
                }
            }
        }

        if (array_key_exists('estimated_hours', $input)) {
            $hours = Validator::estimatedHours($input['estimated_hours']);
            if ($hours === null) {
                $errors['estimated_hours'] = 'estimated_hours must be an integer between 1 and 500.';
            } else {
                $columns['estimated_hours'] = $hours;
            }
        }

        if (array_key_exists('status', $input)) {
            $status = trim((string) $input['status']);
            if (!in_array($status, self::STATUSES, true)) {
                $errors['status'] = 'Status must be one of: pending, completed.';
            } else {
                $columns['status'] = $status;
            }
        }

        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }
        if ($columns === []) {
            throw new ApiException('No valid fields provided for update.', 400);
        }

        $this->assignments->update($id, $userId, $columns);

        return Response::json([
            'success' => true,
            'message' => 'Assignment updated.',
            'data'    => $this->assignments->find($id, $userId),
        ]);
    }

    /** @param array<string, int> $params */
    public function destroy(Request $request, array $params): Response
    {
        if (!$this->assignments->deleteOwned($params['id'], $request->userId())) {
            throw new ApiException('Assignment not found.', 404);
        }

        return Response::json(['success' => true, 'message' => 'Assignment deleted.']);
    }
}

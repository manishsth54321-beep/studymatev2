<?php
declare(strict_types=1);

namespace StudyMate\Http\Controllers;

use StudyMate\Core\Request;
use StudyMate\Core\Response;
use StudyMate\Exceptions\ApiException;
use StudyMate\Repositories\SubjectRepository;
use StudyMate\Support\Validator;

final class SubjectController
{
    private SubjectRepository $subjects;

    public function __construct(?SubjectRepository $subjects = null)
    {
        $this->subjects = $subjects ?? new SubjectRepository();
    }

    /** @param array<string, int> $params */
    public function index(Request $request, array $params = []): Response
    {
        return Response::json(['success' => true, 'data' => $this->subjects->allForUser($request->userId())]);
    }

    /** @param array<string, int> $params */
    public function show(Request $request, array $params): Response
    {
        $subject = $this->subjects->find($params['id'], $request->userId());
        if ($subject === null) {
            throw new ApiException('Subject not found.', 404);
        }

        return Response::json(['success' => true, 'data' => $subject]);
    }

    /** @param array<string, int> $params */
    public function store(Request $request, array $params = []): Response
    {
        $input = $request->json();
        $userId = $request->userId();

        $name = trim((string) ($input['name'] ?? ''));
        $code = trim((string) ($input['code'] ?? ''));
        $description = Validator::optionalText($input['description'] ?? null);

        $errors = [];
        if ($name === '' || mb_strlen($name) > 100) {
            $errors['name'] = 'Subject name is required and must be at most 100 characters.';
        }
        if ($code === '' || mb_strlen($code) > 20) {
            $errors['code'] = 'Subject code is required and must be at most 20 characters.';
        }
        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }

        $id = $this->subjects->create($userId, $name, strtoupper($code), $description);

        return Response::json([
            'success' => true,
            'message' => 'Subject created.',
            'data'    => $this->subjects->find($id, $userId),
        ], 201);
    }

    /** @param array<string, int> $params */
    public function update(Request $request, array $params): Response
    {
        $id = $params['id'];
        $userId = $request->userId();

        if (!$this->subjects->ownedBy($id, $userId)) {
            throw new ApiException('Subject not found.', 404);
        }

        $input = $request->json();
        $columns = [];
        $errors = [];

        if (array_key_exists('name', $input)) {
            $name = trim((string) $input['name']);
            if ($name === '' || mb_strlen($name) > 100) {
                $errors['name'] = 'Subject name must be non-empty and at most 100 characters.';
            } else {
                $columns['name'] = $name;
            }
        }

        if (array_key_exists('code', $input)) {
            $code = trim((string) $input['code']);
            if ($code === '' || mb_strlen($code) > 20) {
                $errors['code'] = 'Subject code must be non-empty and at most 20 characters.';
            } else {
                $columns['code'] = strtoupper($code);
            }
        }

        if (array_key_exists('description', $input)) {
            $columns['description'] = Validator::optionalText($input['description']);
        }

        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }
        if ($columns === []) {
            throw new ApiException('No valid fields provided for update.', 400);
        }

        $this->subjects->update($id, $userId, $columns);

        return Response::json([
            'success' => true,
            'message' => 'Subject updated.',
            'data'    => $this->subjects->find($id, $userId),
        ]);
    }

    /** @param array<string, int> $params */
    public function destroy(Request $request, array $params): Response
    {
        if (!$this->subjects->deleteOwned($params['id'], $request->userId())) {
            throw new ApiException('Subject not found.', 404);
        }

        return Response::json(['success' => true, 'message' => 'Subject deleted.']);
    }
}

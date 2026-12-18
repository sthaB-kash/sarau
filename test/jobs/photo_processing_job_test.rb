require "test_helper"

class PhotoProcessingJobTest < ActiveJob::TestCase
  setup do
    @photo = users(:owner).photos.create!
    @photo.original.attach(io: file_fixture("phone_photo.jpg").open, filename: "room.jpg", content_type: "image/jpeg")
  end

  teardown do
    PhotoStorage.delete_prefixed(@photo.storage_key)
  end

  test "makes WebP sizes, a preview image and a placeholder, then deletes the original" do
    original_key = @photo.original.blob.key
    PhotoProcessingJob.perform_now(@photo)
    @photo.reload

    assert @photo.ready?
    assert_equal [ 1600, 1067 ], [ @photo.width, @photo.height ]
    Photo::WIDTHS.each { |width| assert PhotoStorage.exist?(@photo.file_key("#{width}.webp")), width }
    assert PhotoStorage.exist?(@photo.file_key("og.jpg"))
    assert_match %r{\Adata:image/webp;base64,}, @photo.placeholder

    assert_not @photo.original.attached?
    assert_not ActiveStorage::Blob.service.exist?(original_key)
  end

  test "never upscales small photos" do
    PhotoProcessingJob.perform_now(@photo)
    image = Vips::Image.new_from_file(PhotoStorage.service.path_for(@photo.file_key("1600.webp")))
    assert_operator image.width, :<=, 1800
  end

  test "removes EXIF and GPS data" do
    original = Vips::Image.new_from_file(file_fixture("phone_photo.jpg").to_s)
    assert original.get_fields.any? { |field| field.include?("GPS") }, "fixture should carry GPS data"

    PhotoProcessingJob.perform_now(@photo)
    %w[400.webp 900.webp 1600.webp og.jpg].each do |name|
      image = Vips::Image.new_from_file(PhotoStorage.service.path_for(@photo.file_key(name)))
      assert_empty image.get_fields.grep(/exif|GPS|xmp/i), name
    end
  end

  test "rejects a file that is not really an image, whatever it claims" do
    photo = users(:owner).photos.create!
    photo.original.attach(io: StringIO.new("<?php echo 1; ?>"), filename: "room.jpg", content_type: "image/jpeg")
    PhotoProcessingJob.perform_now(photo)
    assert photo.reload.failed?
    assert_not photo.original.attached?
  end

  test "rejects a file over 12 MB, whatever the phone said" do
    photo = users(:owner).photos.create!
    photo.original.attach(io: StringIO.new("x" * (Photo::MAX_BYTES + 1)), filename: "big.jpg", content_type: "image/jpeg")
    PhotoProcessingJob.perform_now(photo)
    assert photo.reload.failed?
  end

  test "runs on the photos queue" do
    assert_equal "photos", PhotoProcessingJob.new.queue_name
  end
end

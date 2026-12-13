import { renderAsync } from 'docx-preview';
import { strFromU8, unzipSync } from 'fflate';

window.renderStudyDocumentPreview = async (root, extension, encodedBytes) => {
  const binary = atob(encodedBytes);
  const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));

  if (extension === 'docx') {
    await renderAsync(bytes.buffer, root, root, {
      breakPages: true,
      ignoreWidth: false,
      ignoreHeight: false,
      renderHeaders: true,
      renderFooters: true,
      renderAltChunks: false,
    });
    const pageCount = root.querySelectorAll('.docx').length;
    if (pageCount > 0) {
      window.parent.postMessage(
        { type: 'vstudy-document-page-count', count: pageCount },
        '*',
      );
    }
    return;
  }

  if (extension !== 'pptx') {
    throw new Error('Định dạng xem trước không được hỗ trợ.');
  }

  const archive = unzipSync(bytes);
  const slideFiles = Object.keys(archive)
    .filter((path) => /^ppt\/slides\/slide\d+\.xml$/.test(path))
    .sort((left, right) =>
      left.localeCompare(right, undefined, { numeric: true }),
    );
  if (slideFiles.length === 0) {
    throw new Error('Không tìm thấy nội dung slide trong tệp PPTX.');
  }

  root.replaceChildren();
  for (const [index, path] of slideFiles.entries()) {
    const xml = strFromU8(archive[path]);
    const slide = document.createElement('article');
    slide.className = 'slide';
    const heading = document.createElement('h2');
    heading.textContent = `Slide ${index + 1}`;
    const content = document.createElement('p');
    content.textContent = [...xml.matchAll(/<a:t\b[^>]*>([\s\S]*?)<\/a:t>/g)]
      .map((match) => decodeXml(match[1]))
      .filter(Boolean)
      .join(' ') || 'Slide không có nội dung văn bản.';
    slide.append(heading, content);
    root.append(slide);
  }
};

function decodeXml(value) {
  return value.replace(
    /&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos);/gi,
    (entity, name) => {
      if (name[0] === '#') {
        const code = name[1]?.toLowerCase() === 'x'
          ? Number.parseInt(name.slice(2), 16)
          : Number.parseInt(name.slice(1), 10);
        return Number.isFinite(code) && code <= 0x10ffff
          ? String.fromCodePoint(code)
          : entity;
      }
      return ({ amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" })[
        name.toLowerCase()
      ] ?? entity;
    },
  );
}

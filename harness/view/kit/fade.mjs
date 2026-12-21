// Set the opacity of everything an object holds, so a part made of several
// shapes fades as one.
export function fade(object, opacity) {
  const level = Math.min(1, Math.max(0, opacity));
  object.traverse(child => {
    if (child.material) child.material.opacity = level;
  });
}
